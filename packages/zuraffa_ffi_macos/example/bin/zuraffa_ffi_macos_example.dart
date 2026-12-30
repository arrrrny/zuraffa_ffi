import 'dart:io';

import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_ffi_macos/zuraffa_ffi_macos.dart';
import 'package:zuraffa_ffi_platform_interface/zuraffa_ffi_platform_interface.dart';

void _expect(bool condition, String message) {
  if (!condition) {
    throw StateError('Assertion failed: $message');
  }
}

Future<void> main() async {
  final context = ZfaContext.root();

  // 1. Unwired registration returns typed channel_not_wired failure.
  final unwiredRegistry = FfiRegistry();
  registerMacosFfiDependencies(unwiredRegistry);
  final unwiredPort = unwiredRegistry.resolve<FfiPort>();
  final unwiredRes = await unwiredPort.isSupported(context);
  _expect(
    unwiredRes.errorOrNull is UnexpectedFailure &&
        unwiredRes.errorOrNull?.code == 'channel_not_wired',
    'unwired macOS adapter returns channel_not_wired',
  );

  // 2. Wired registration records method names & args over fake ChannelInvoke.
  final calls = <(String, Map<String, Object?>)>[];
  String? errorCode;
  Object? overrideInvokeResult;
  var throwOnDispose = false;

  final channel = MacosFfiChannel(
    invoke: (method, args) {
      calls.add((method, args));
      if (method == 'dispose' && throwOnDispose) {
        throw StateError('channel already detached');
      }
      if (errorCode != null) {
        return {
          'error': {'code': errorCode, 'message': 'macos:$errorCode'},
        };
      }
      return switch (method) {
        'isSupported' => const {'supported': true},
        'load' => const {'byteLength': 8192},
        'invoke' =>
          overrideInvokeResult ??
              {
                'values': [19, '9007199254740993', 3.5],
              },
        'unload' => const <String, Object?>{},
        'dispose' => const <String, Object?>{},
        _ => null,
      };
    },
  );

  final registry = FfiRegistry();
  registerMacosFfiDependencies(
    registry,
    channel: channel,
    timeout: const Duration(seconds: 5),
  );
  final port = registry.resolve<FfiPort>();
  _expect(port is MacosFfiPort, 'registered port is MacosFfiPort');

  _expect((await port.isSupported(context)).valueOrNull == true, 'isSupported');
  final module = await port.load(
    id: 'lib',
    libraryPath: 'libdemo.dylib',
    context: context,
  );
  _expect(
    module.valueOrNull?.id == 'lib' && module.valueOrNull?.byteLength == 8192,
    'load preserves id and byteLength',
  );

  final invokeRes = await port.invoke(
    id: 'lib',
    export: 'compute',
    args: [const FfiI32(19), FfiI64(BigInt.parse('9007199254740993'))],
    context: context,
  );
  final values = invokeRes.valueOrNull;
  _expect(values != null && values.length == 3, 'invoke decodes 3 values');
  _expect(values![0] is FfiI32 && (values[0] as FfiI32).value == 19, 'i32');
  _expect(
    values[1] is FfiI64 &&
        (values[1] as FfiI64).value == BigInt.parse('9007199254740993'),
    'i64',
  );
  _expect(values[2] is FfiF64 && (values[2] as FfiF64).value == 3.5, 'f64');

  // Verify exact channel method names and encoded arguments.
  _expect(calls[0].$1 == 'isSupported', 'method 0 is isSupported');
  _expect(
    calls[1].$1 == 'load' && calls[1].$2['libraryPath'] == 'libdemo.dylib',
    'method 1 is load with libraryPath',
  );
  _expect(
    calls[2].$1 == 'invoke' &&
        calls[2].$2['export'] == 'compute' &&
        (calls[2].$2['args'] as List).last == '9007199254740993',
    'method 2 is invoke with encoded i64 decimal string',
  );

  // Malformed invoke responses map to typed failures.
  overrideInvokeResult = const {'values': 'not-a-list'};
  final badList = await port.invoke(id: 'lib', export: 'x', context: context);
  _expect(
    badList.errorOrNull?.code == 'malformed_response',
    'missing/non-list values returns malformed_response',
  );
  overrideInvokeResult = const {
    'values': ['bad-bigint'],
  };
  final badElem = await port.invoke(id: 'lib', export: 'x', context: context);
  _expect(
    badElem.errorOrNull?.code == 'malformed_value',
    'invalid element returns malformed_value',
  );
  overrideInvokeResult = null;

  _expect((await port.unload(id: 'lib', context: context)).isOk, 'unload ok');

  // 3. Verify taxonomy parity across all PlatformFfiErrorTaxonomy codes,
  // including missing-symbol and unknown platform error codes.
  final expectedFailures = <String, Type>{
    'timeout': TimeoutFailure,
    'user_cancelled': CancelledFailure,
    'not_supported': PolicyDeniedFailure,
    'api_unavailable': PolicyDeniedFailure,
    'permission_denied': PolicyDeniedFailure,
    'unauthenticated': UnauthenticatedFailure,
    'unauthorized': UnauthenticatedFailure,
    'symbol_not_found': UnexpectedFailure,
    'unknown_macos_code': UnexpectedFailure,
  };
  for (final entry in expectedFailures.entries) {
    errorCode = entry.key;
    final res = await port.isSupported(context);
    _expect(
      res.errorOrNull.runtimeType == entry.value &&
          res.errorOrNull?.code == entry.key,
      'macOS taxonomy maps ${entry.key} to ${entry.value}',
    );
  }
  errorCode = null;

  // 4. dispose() runs once and swallows transport failures.
  throwOnDispose = true;
  final callsBeforeDispose = calls.length;
  await port.dispose();
  await port.dispose();
  _expect(
    calls.length == callsBeforeDispose + 1 && calls.last.$1 == 'dispose',
    'dispose invokes channel once and never throws',
  );

  stdout.writeln('[PASS] REQ-09: zuraffa_ffi_macos Adapter Offline');
  stdout.writeln('ALL CHECKS PASSED');
}
