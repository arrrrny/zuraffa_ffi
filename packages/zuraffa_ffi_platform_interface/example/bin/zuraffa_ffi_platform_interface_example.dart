import 'dart:async';
import 'dart:io';

import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_ffi_platform_interface/zuraffa_ffi_platform_interface.dart';

int? _mainIsolateMarker;

int? _readIsolateMarker(int _) => _mainIsolateMarker;

int _doubleValue(int x) => x * 2;

int _throwOnZero(int x) => x == 0 ? throw StateError('boom') : x;

int _sleepMs(int ms) {
  sleep(Duration(milliseconds: ms));
  return ms;
}

void _expect(bool condition, String message) {
  if (!condition) {
    throw StateError('Assertion failed: $message');
  }
}

void _expectThrows<T extends Object>(void Function() action, String message) {
  try {
    action();
  } on T {
    return;
  }
  throw StateError('Expected $T: $message');
}

// WORKAROUND(ffi-value-equality): https://github.com/arrrrny/zuraffa_ffi/issues/29 — .workarounds/ffi-value-equality/workaround.md
// FfiI32, FfiI64, FfiF32, and FfiF64 currently inherit Object identity
// equality instead of overriding operator == and hashCode. Compare by variant
// and scalar payload until issue #29 lands.
bool _ffiValuesEqual(FfiValue a, FfiValue b) => switch ((a, b)) {
  (FfiI32(value: final x), FfiI32(value: final y)) => x == y,
  (FfiI64(value: final x), FfiI64(value: final y)) => x == y,
  (FfiF32(value: final x), FfiF32(value: final y)) => x == y,
  (FfiF64(value: final x), FfiF64(value: final y)) => x == y,
  _ => false,
};

String _describeFfiValue(FfiValue value) => switch (value) {
  FfiI32(:final value) => 'i32:$value',
  FfiI64(:final value) => 'i64:$value',
  FfiF32(:final value) => 'f32:$value',
  FfiF64(:final value) => 'f64:$value',
};

final class _FakePort implements FfiPort {
  int disposeCount = 0;

  @override
  Future<Result<bool, AppFailure>> isSupported(ZfaContext context) async {
    final abort = context.abortFailure;
    if (abort != null) return Err<bool, AppFailure>(abort);
    return const Ok<bool, AppFailure>(true);
  }

  @override
  Future<Result<FfiModule, AppFailure>> load({
    required String id,
    String? libraryPath,
    required ZfaContext context,
  }) async {
    final abort = context.abortFailure;
    if (abort != null) return Err<FfiModule, AppFailure>(abort);
    return Ok<FfiModule, AppFailure>(FfiModule(id: id));
  }

  @override
  Future<Result<List<FfiValue>, AppFailure>> invoke({
    required String id,
    required String export,
    List<FfiValue> args = const [],
    required ZfaContext context,
  }) async {
    final abort = context.abortFailure;
    if (abort != null) return Err<List<FfiValue>, AppFailure>(abort);
    return Ok<List<FfiValue>, AppFailure>(args);
  }

  @override
  Future<Result<void, AppFailure>> unload({
    required String id,
    required ZfaContext context,
  }) async {
    final abort = context.abortFailure;
    if (abort != null) return Err<void, AppFailure>(abort);
    return const Ok<void, AppFailure>(null);
  }

  @override
  Future<void> dispose() async {
    disposeCount++;
  }
}

Future<void> _verifyReq02(ZfaContext context) async {
  // FfiRegistry isolation & error guards.
  final regA = FfiRegistry();
  final regB = FfiRegistry();
  final portA = _FakePort();

  _expect(!regA.isRegistered<FfiPort>(), 'regA starts empty');
  _expectThrows<StateError>(
    () => regA.resolve<FfiPort>(),
    'resolving unregistered type throws StateError',
  );
  regA.register<FfiPort>(portA);
  _expect(regA.isRegistered<FfiPort>(), 'regA has FfiPort');
  _expect(!regB.isRegistered<FfiPort>(), 'regB is isolated from regA');
  _expect(identical(regA.resolve<FfiPort>(), portA), 'regA resolves portA');
  _expectThrows<StateError>(
    () => regA.register<FfiPort>(_FakePort()),
    'duplicate register throws StateError',
  );
  regA.unregister<FfiPort>();
  _expect(!regA.isRegistered<FfiPort>(), 'unregister removes FfiPort');
  regA.register<FfiPort>(portA);
  regA.reset();
  _expect(!regA.isRegistered<FfiPort>(), 'reset clears registry');

  // ffiPlatformPorts override & reset.
  final overridePort = _FakePort();
  ffiPlatformPorts.register(overridePort);
  _expect(
    identical(ffiPlatformPorts.port, overridePort),
    'ffiPlatformPorts returns override',
  );
  await ffiPlatformPorts.resetForTesting();
  _expect(
    ffiPlatformPorts.port is NativeFfiPort,
    'resetForTesting restores default NativeFfiPort factory',
  );
  await ffiPlatformPorts.resetForTesting();

  // FfiPluginModule lifecycle (including stop before start & double stop).
  final earlyStopPort = _FakePort();
  final earlyStopModule = FfiPluginModule(port: earlyStopPort);
  await earlyStopModule.stop();
  await earlyStopModule.stop();
  _expect(
    earlyStopPort.disposeCount == 1,
    'stop() before start() disposes port exactly once',
  );

  final modulePort = _FakePort();
  final module = FfiPluginModule(port: modulePort);
  _expect(module.id == 'zuraffa_ffi', 'FfiPluginModule.id');
  _expect(module.dependsOn.isEmpty, 'FfiPluginModule.dependsOn');
  final cancelledToken = CancellationToken()..cancel('stopped');
  final cancelledCtx = ZfaContext.root(cancellation: cancelledToken);
  final abortedStart = await module.start(cancelledCtx);
  _expect(
    abortedStart.errorOrNull is CancelledFailure,
    'FfiPluginModule.start(cancelled) returns CancelledFailure',
  );
  final started = await module.start(context);
  _expect(started.isOk, 'FfiPluginModule.start(root) returns Ok');
  await module.stop();
  await module.stop();
  _expect(modulePort.disposeCount == 1, 'FfiPluginModule.stop() is idempotent');

  // FfiException metadata & normalization.
  const exc = FfiException('codec_err', 'bad payload', recoverable: true);
  _expect(exc.code == 'codec_err', 'FfiException.code');
  _expect(exc.message == 'bad payload', 'FfiException.message');
  _expect(exc.recoverable, 'FfiException.recoverable');
  _expect(
    exc.toString().contains('codec_err') && exc.toString().contains('true'),
    'FfiException.toString includes metadata',
  );
  final mapped = exc.toFailure();
  _expect(
    mapped is UnexpectedFailure && mapped.code == 'codec_err',
    'FfiException.toFailure() maps to UnexpectedFailure',
  );

  stdout.writeln('[PASS] REQ-02: Core Port, Registry & Lifecycle');
}

void _verifyReq03() {
  final samples = <FfiValue>[
    const FfiI32(0),
    const FfiI32(-2147483648),
    const FfiI32(2147483647),
    FfiI64(BigInt.parse('-9223372036854775808')),
    FfiI64(BigInt.parse('9223372036854775807')),
    const FfiF32(-0.0),
    const FfiF32(1.5),
    const FfiF32(double.infinity),
    const FfiF32(double.nan),
    const FfiF64(0.5),
    const FfiF64(-123.456),
    const FfiF64(double.negativeInfinity),
  ];

  final descriptions = [for (final s in samples) _describeFfiValue(s)];
  _expect(
    descriptions.length == samples.length,
    'exhaustive switch matches all 4 FfiValue variants',
  );

  // Round-trip encode / decode contract.
  _expect(
    _ffiValuesEqual(FfiValue.decode(const FfiI32(42).encode()), FfiI32(42)),
    'FfiI32 round-trip',
  );
  final big = BigInt.parse('9007199254740993');
  _expect(
    _ffiValuesEqual(FfiValue.decode(FfiI64(big).encode()), FfiI64(big)),
    'FfiI64 round-trip via decimal string',
  );
  _expect(
    _ffiValuesEqual(FfiValue.decode(const FfiF64(0.5).encode()), FfiF64(0.5)),
    'FfiF64 round-trip',
  );
  // Note: channel transport carries a single double representation, so FfiF32
  // encodes as double and decodes as FfiF64.
  _expect(
    FfiValue.decode(const FfiF32(0.5).encode()) is FfiF64,
    'FfiF32 decodes as FfiF64 over untyped channel double',
  );
  _expect(
    !_ffiValuesEqual(FfiI32(1), FfiI64(BigInt.one)),
    'cross-variant values compare unequal',
  );

  // Confirm malformed payloads raise typed FfiException(malformed_value).
  for (final bad in <Object?>['not-a-number', true, const <int>[]]) {
    try {
      FfiValue.decode(bad);
      throw StateError('Expected FfiException for $bad');
    } on FfiException catch (e) {
      _expect(
        e.code == 'malformed_value' && !e.recoverable,
        'malformed payload yields non-recoverable FfiException',
      );
    }
  }

  stdout.writeln(
    '[WORKAROUND arrrrny/zuraffa_ffi#29] REQ-03: Primitive FfiValue Union '
    '(non-const == and hashCode checked structurally via _ffiValuesEqual)',
  );
}

Future<void> _verifyReq04(ZfaContext context) async {
  // FfiNativeBuffer safety probes.
  final buffer = FfiNativeBuffer.allocate(16);
  _expect(buffer.lengthInBytes == 16, 'buffer length');
  _expect(buffer.pointer.address != 0, 'buffer pointer non-zero');
  _expect(buffer.readBytes(16).every((b) => b == 0), 'buffer is zeroed');
  buffer.writeBytes(const [1, 2, 3, 4]);
  _expect(buffer.readBytes(4).join(',') == '1,2,3,4', 'buffer byte round-trip');
  buffer.writeUtf8('héllo');
  _expect(buffer.readUtf8() == 'héllo', 'buffer UTF-8 round-trip');
  _expectThrows<RangeError>(
    () => buffer.writeBytes(List<int>.filled(17, 1)),
    'oversized writeBytes throws RangeError',
  );
  _expectThrows<RangeError>(
    () => buffer.writeUtf8('1234567890123456'),
    'writeUtf8 requires NUL byte',
  );
  buffer.release();
  buffer.release(); // idempotent double-release
  _expect(buffer.isReleased, 'buffer reports released');
  _expectThrows<StateError>(
    () => buffer.pointer,
    'pointer throws after release',
  );
  _expectThrows<StateError>(
    () => buffer.readBytes(1),
    'readBytes throws after release',
  );

  // Zero-byte allocation and double-release safety.
  final zeroBuffer = FfiNativeBuffer.allocate(0);
  _expect(zeroBuffer.lengthInBytes == 0, 'zero buffer length');
  _expectThrows<RangeError>(
    () => zeroBuffer.writeUtf8(''),
    'zero buffer refuses NUL-terminated UTF-8 write',
  );
  zeroBuffer.release();
  zeroBuffer.release();
  _expect(zeroBuffer.isReleased, 'zero buffer double-release is safe');
  _expectThrows<RangeError>(
    () => FfiNativeBuffer.allocate(-1),
    'negative allocation rejected',
  );

  // FfiLibrary missing-library & process/executable probes.
  try {
    FfiLibrary.open('missing', '/nonexistent/path/libzuraffa_missing.dylib');
    throw StateError('Expected FfiException(library_not_found)');
  } on FfiException catch (e) {
    _expect(e.code == 'library_not_found', 'missing library throws typed code');
  }

  final procLib = FfiLibrary.process('proc');
  try {
    procLib.lookup('__zuraffa_definitely_missing_symbol__');
    throw StateError('Expected FfiException(symbol_not_found)');
  } on FfiException catch (e) {
    _expect(e.code == 'symbol_not_found', 'missing symbol throws typed code');
  }
  procLib.close();
  procLib.close(); // idempotent
  _expect(procLib.isClosed, 'FfiLibrary.isClosed is true');
  _expectThrows<StateError>(
    () => procLib.lookup('malloc'),
    'lookup after close throws StateError',
  );

  final exeLib = FfiLibrary.executable('exe');
  exeLib.close();

  // NativeFfiPort lifecycle & error mapping.
  final port = NativeFfiPort();
  _expect(
    (await port.isSupported(context)).valueOrNull == true,
    'NativeFfiPort.isSupported returns Ok(true)',
  );

  final missingLoad = await port.load(
    id: 'missing',
    libraryPath: '/nonexistent/path/libzuraffa_missing.dylib',
    context: context,
  );
  _expect(
    missingLoad.errorOrNull is UnexpectedFailure &&
        missingLoad.errorOrNull?.code == 'library_not_found',
    'missing library maps to typed UnexpectedFailure(library_not_found)',
  );

  final procLoad = await port.load(id: 'proc', context: context);
  _expect(procLoad.isOk, 'process image load succeeds');
  final dupLoad = await port.load(id: 'proc', context: context);
  _expect(
    dupLoad.errorOrNull is ConflictFailure &&
        dupLoad.errorOrNull?.code == 'already_loaded',
    'duplicate load returns ConflictFailure(already_loaded)',
  );
  final badSymbol = await port.invoke(
    id: 'proc',
    export: '__zuraffa_missing_sym__',
    context: context,
  );
  _expect(
    badSymbol.errorOrNull is UnexpectedFailure &&
        badSymbol.errorOrNull?.code == 'symbol_not_found',
    'missing symbol returns UnexpectedFailure(symbol_not_found)',
  );
  final badSig = await port.invoke(
    id: 'proc',
    export: 'anything',
    args: const [FfiI32(1), FfiI32(2), FfiI32(3)],
    context: context,
  );
  _expect(
    badSig.errorOrNull is UnexpectedFailure &&
        badSig.errorOrNull?.code == 'unsupported_signature',
    '3-arg invoke returns unsupported_signature',
  );
  final notLoaded = await port.unload(id: 'nope', context: context);
  _expect(
    notLoaded.errorOrNull is NotFoundFailure &&
        notLoaded.errorOrNull?.code == 'not_loaded',
    'unload unknown id returns NotFoundFailure(not_loaded)',
  );
  _expect((await port.unload(id: 'proc', context: context)).isOk, 'unload ok');
  await port.dispose();
  await port.dispose();
  final afterDispose = await port.load(id: 'late', context: context);
  _expect(
    afterDispose.errorOrNull is UnexpectedFailure &&
        afterDispose.errorOrNull?.code == 'port_disposed',
    'load after dispose returns port_disposed',
  );

  stdout.writeln('[PASS] REQ-04: dart:ffi Bindings & Memory Safety');
}

Future<void> _verifyReq05() async {
  const pool = FfiComputePool();

  // Confirm execution happens off the main isolate.
  _mainIsolateMarker = 77;
  final isolateResult = await pool.run(0, _readIsolateMarker);
  _expect(
    isolateResult.isOk && isolateResult.valueOrNull == null,
    'FfiComputePool runs callback off main isolate',
  );

  // Nominal computation.
  final nominal = await pool.run(21, _doubleValue);
  _expect(nominal.valueOrNull == 42, 'FfiComputePool returns Ok(42)');

  // Pre-cancelled context never invokes work.
  final cancelledToken = CancellationToken()..cancel('user cancelled');
  final cancelledCtx = ZfaContext.root(cancellation: cancelledToken);
  var ran = false;
  final preCancelled = await pool.run(1, (v) {
    ran = true;
    return v;
  }, context: cancelledCtx);
  _expect(!ran, 'pre-cancelled task does not run');
  _expect(
    preCancelled.errorOrNull is CancelledFailure,
    'pre-cancelled task returns CancelledFailure',
  );

  // Already-expired deadline returns TimeoutFailure.
  final expiredCtx = ZfaContext.root(
    deadline: DateTime.now().subtract(const Duration(seconds: 1)),
  );
  final expired = await pool.run(1, _doubleValue, context: expiredCtx);
  _expect(
    expired.errorOrNull is TimeoutFailure,
    'expired deadline returns TimeoutFailure',
  );

  // In-flight deadline expiry returns TimeoutFailure promptly.
  final shortDeadlineCtx = ZfaContext.root(
    deadline: DateTime.now().add(const Duration(milliseconds: 80)),
  );
  final timedOut = await pool.run(500, _sleepMs, context: shortDeadlineCtx);
  _expect(
    timedOut.errorOrNull is TimeoutFailure,
    'in-flight deadline returns TimeoutFailure',
  );

  // Throwing callback surfaces Err(UnexpectedFailure), not an unhandled error.
  final thrown = await pool.run(0, _throwOnZero);
  _expect(
    thrown.errorOrNull is UnexpectedFailure,
    'throwing callback returns UnexpectedFailure',
  );

  // Long deadline watcher is cancelled once work completes so CLI exits fast.
  final timers = <Timer>[];
  await runZoned(
    () async {
      final ctx = ZfaContext.root(
        deadline: DateTime.now().add(const Duration(seconds: 30)),
      );
      final res = await pool.run(10, _doubleValue, context: ctx);
      _expect(res.valueOrNull == 20, 'deadline-guarded task returns Ok(20)');
    },
    zoneSpecification: ZoneSpecification(
      createTimer: (self, parent, zone, duration, callback) {
        final t = parent.createTimer(zone, duration, callback);
        timers.add(t);
        return t;
      },
    ),
  );
  _expect(
    timers.where((t) => t.isActive).isEmpty,
    'no active deadline timer left behind',
  );

  stdout.writeln('[PASS] REQ-05: Off-Main-Isolate FfiComputePool');
}

Future<void> _verifyReq06(ZfaContext context) async {
  // Taxonomy matrix covering every known code and unknown fallback.
  final cases = <String, Type>{
    'timeout': TimeoutFailure,
    'user_cancelled': CancelledFailure,
    'not_supported': PolicyDeniedFailure,
    'api_unavailable': PolicyDeniedFailure,
    'permission_denied': PolicyDeniedFailure,
    'unauthenticated': UnauthenticatedFailure,
    'unauthorized': UnauthenticatedFailure,
    'novel_vendor_code': UnexpectedFailure,
  };

  for (final entry in cases.entries) {
    final failure = PlatformFfiErrorTaxonomy.map(entry.key, 'msg:${entry.key}');
    _expect(
      failure.runtimeType == entry.value,
      'taxonomy maps ${entry.key} to ${entry.value}',
    );
    _expect(
      failure.code == entry.key && failure.message == 'msg:${entry.key}',
      'taxonomy preserves code and message for ${entry.key}',
    );
  }

  // Envelope: valid map, null, malformed payload, native error, thrown error,
  // timeout, pre-cancel, post-cancel.
  FutureOr<Object?> fakeInvokeImpl(
    String method,
    Map<String, Object?> args,
  ) async {
    return switch (method) {
      'ok' => {'value': args['x']},
      'null' => null,
      'malformed' => 'not-a-map',
      'error' => {
        'error': {'code': 'permission_denied', 'message': 'no access'},
      },
      'custom' => {
        'error': {'code': 'vendor_rate_limit', 'message': 'slow down'},
      },
      'throw' => throw StateError('transport broke'),
      'slow' => await Future<Map<String, Object?>>.delayed(
        const Duration(milliseconds: 250),
        () => const {'ok': true},
      ),
      _ => null,
    };
  }

  AppFailure? customMapperImpl(String code, String message) =>
      code == 'vendor_rate_limit'
      ? AppFailure.rateLimit(message: message, code: code)
      : PlatformFfiErrorTaxonomy.map(code, message);

  const ChannelInvoke? unusedChannelTypeCheck = null;
  const PlatformErrorMapper? unusedMapperTypeCheck = null;
  _expect(
    unusedChannelTypeCheck == null && unusedMapperTypeCheck == null,
    'ChannelInvoke and PlatformErrorMapper typedefs are exported',
  );

  final ChannelInvoke fakeInvoke = fakeInvokeImpl;
  final PlatformErrorMapper customMapper = customMapperImpl;

  final envelope = PlatformFfiEnvelope(
    invoke: fakeInvoke,
    mapNativeError: customMapper,
    timeout: const Duration(milliseconds: 60),
  );

  final okRes = await envelope.call('ok', const {'x': 9}, context: context);
  _expect(okRes.valueOrNull?['value'] == 9, 'envelope forwards map result');

  final nullRes = await envelope.call('null', const {}, context: context);
  _expect(nullRes.isOk && nullRes.valueOrNull == null, 'envelope allows null');

  final badRes = await envelope.call('malformed', const {}, context: context);
  _expect(
    badRes.errorOrNull is UnexpectedFailure &&
        badRes.errorOrNull?.code == 'malformed_response',
    'non-map payload yields malformed_response',
  );

  final nativeErr = await envelope.call('error', const {}, context: context);
  _expect(
    nativeErr.errorOrNull is PolicyDeniedFailure &&
        nativeErr.errorOrNull?.code == 'permission_denied',
    'native error maps via taxonomy',
  );

  final customErr = await envelope.call('custom', const {}, context: context);
  _expect(
    customErr.errorOrNull is RateLimitFailure &&
        customErr.errorOrNull?.code == 'vendor_rate_limit',
    'custom PlatformErrorMapper overrides taxonomy',
  );

  final thrownErr = await envelope.call('throw', const {}, context: context);
  _expect(
    thrownErr.errorOrNull is UnexpectedFailure,
    'thrown transport error normalized to UnexpectedFailure',
  );

  final slowErr = await envelope.call('slow', const {}, context: context);
  _expect(
    slowErr.errorOrNull is TimeoutFailure &&
        slowErr.errorOrNull?.code == 'timeout',
    'envelope timeout maps to TimeoutFailure(timeout)',
  );

  final cancelledToken = CancellationToken()..cancel('before call');
  var called = false;
  final preCancelledEnv = PlatformFfiEnvelope(
    invoke: (_, _) {
      called = true;
      return const {};
    },
  );
  final preCancelledRes = await preCancelledEnv.call(
    'ok',
    const {},
    context: ZfaContext.root(cancellation: cancelledToken),
  );
  _expect(!called, 'pre-cancelled envelope never calls transport');
  _expect(
    preCancelledRes.errorOrNull is CancelledFailure,
    'pre-cancelled envelope returns CancelledFailure',
  );

  final postCancelToken = CancellationToken();
  final postCancelEnv = PlatformFfiEnvelope(
    invoke: (_, _) {
      postCancelToken.cancel('cancelled mid-flight');
      return const {'value': 123};
    },
  );
  final postCancelRes = await postCancelEnv.call(
    'ok',
    const {},
    context: ZfaContext.root(cancellation: postCancelToken),
  );
  _expect(
    postCancelRes.errorOrNull is CancelledFailure,
    'post-call cancellation overrides payload',
  );

  stdout.writeln('[PASS] REQ-06: Channel Envelope & Error Taxonomy');
}

Future<void> main() async {
  final context = ZfaContext.root();
  await _verifyReq02(context);
  _verifyReq03();
  await _verifyReq04(context);
  await _verifyReq05();
  await _verifyReq06(context);
  stdout.writeln('ALL CHECKS PASSED');
}
