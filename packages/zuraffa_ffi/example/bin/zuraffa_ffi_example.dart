import 'dart:io';

import 'package:zuraffa_ffi/zuraffa_ffi.dart';
// WORKAROUND(missing-ffi-barrel-reexports): https://github.com/arrrrny/zuraffa_ffi/issues/28 — .workarounds/missing-ffi-barrel-reexports/workaround.md
// README.md promises FfiLibrary, FfiNativeBuffer, NativeFfiPort, and
// FfiComputePool from zuraffa_ffi.dart, but the barrel's show(...) list omits
// them. Import them directly from zuraffa_ffi_platform_interface to verify
// their types remain reachable in the federated workspace.
import 'package:zuraffa_ffi_platform_interface/zuraffa_ffi_platform_interface.dart'
    show
        ChannelInvoke,
        FfiComputePool,
        FfiLibrary,
        FfiNativeBuffer,
        NativeFfiPort,
        PlatformErrorMapper,
        PlatformFfiEnvelope,
        PlatformFfiErrorTaxonomy;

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

final class _FakeFfiPort implements FfiPort {
  final Map<String, FfiModule> modules = {};
  int invokeCount = 0;
  int disposeCount = 0;
  bool shouldSupport = true;

  @override
  Future<Result<bool, AppFailure>> isSupported(ZfaContext context) async {
    final abort = context.abortFailure;
    if (abort != null) return Err<bool, AppFailure>(abort);
    return Ok<bool, AppFailure>(shouldSupport);
  }

  @override
  Future<Result<FfiModule, AppFailure>> load({
    required String id,
    String? libraryPath,
    required ZfaContext context,
  }) async {
    final abort = context.abortFailure;
    if (abort != null) return Err<FfiModule, AppFailure>(abort);
    final module = FfiModule(id: id, byteLength: 1024);
    modules[id] = module;
    return Ok<FfiModule, AppFailure>(module);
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
    invokeCount++;
    return Ok<List<FfiValue>, AppFailure>(args);
  }

  @override
  Future<Result<void, AppFailure>> unload({
    required String id,
    required ZfaContext context,
  }) async {
    final abort = context.abortFailure;
    if (abort != null) return Err<void, AppFailure>(abort);
    modules.remove(id);
    return const Ok<void, AppFailure>(null);
  }

  @override
  Future<void> dispose() async {
    disposeCount++;
    modules.clear();
  }
}

Future<void> main() async {
  final context = ZfaContext.root();

  // 1. Unwired placeholder registration surfaces typed port_not_wired failure.
  final unwiredRegistry = FfiRegistry();
  registerFfiDependencies(unwiredRegistry);
  final unwiredService = unwiredRegistry.resolve<FfiService>();
  final unwiredSupported = await unwiredService.supported(context);
  _expect(unwiredSupported.isErr, 'unwired supported() should return Err');
  _expect(
    unwiredSupported.errorOrNull is UnexpectedFailure &&
        unwiredSupported.errorOrNull?.code == 'port_not_wired',
    'unwired supported() should return UnexpectedFailure(port_not_wired)',
  );

  // Duplicate registration must fail loudly with StateError.
  _expectThrows<StateError>(
    () => registerFfiDependencies(unwiredRegistry),
    'duplicate registerFfiDependencies must throw StateError',
  );

  // 2. Wired fake port exercises full FfiService lifecycle and failure paths.
  final fakePort = _FakeFfiPort();
  final registry = FfiRegistry();
  registerFfiDependencies(registry, port: fakePort);
  final service = registry.resolve<FfiService>();

  final supported = await service.supported(context);
  _expect(supported.valueOrNull == true, 'supported() should return Ok(true)');

  final initialModules = service.loadedModules(context);
  _expect(
    initialModules.valueOrNull?.isEmpty == true,
    'loadedModules() starts empty',
  );

  // Aborted context surfaces typed TimeoutFailure on synchronous read.
  final abortedContext = ZfaContext.root(
    deadline: DateTime.now().subtract(const Duration(seconds: 1)),
  );
  final abortedRead = service.loadedModules(abortedContext);
  _expect(
    abortedRead.errorOrNull is TimeoutFailure,
    'loadedModules(expired deadline) should return TimeoutFailure',
  );

  // Call & unload before load return typed NotFoundFailure(not_loaded).
  final callBeforeLoad = await service.call(
    id: 'math',
    export: 'add',
    context: context,
  );
  _expect(
    callBeforeLoad.errorOrNull is NotFoundFailure &&
        callBeforeLoad.errorOrNull?.code == 'not_loaded',
    'call before load must return NotFoundFailure(not_loaded)',
  );
  final unloadBeforeLoad = await service.unload(id: 'math', context: context);
  _expect(
    unloadBeforeLoad.errorOrNull is NotFoundFailure &&
        unloadBeforeLoad.errorOrNull?.code == 'not_loaded',
    'unload before load must return NotFoundFailure(not_loaded)',
  );

  // Load, duplicate load, invoke, unload.
  final loaded = await service.load(
    id: 'math',
    libraryPath: '/virtual/libmath.so',
    context: context,
  );
  _expect(loaded.valueOrNull?.id == 'math', 'load returns FfiModule(math)');
  _expect(
    loaded.valueOrNull?.byteLength == 1024,
    'load preserves byteLength metadata',
  );
  _expect(
    service.loadedModules(context).valueOrNull?.contains('math') == true,
    'loadedModules tracks math',
  );

  final duplicateLoad = await service.load(id: 'math', context: context);
  _expect(
    duplicateLoad.errorOrNull is ConflictFailure &&
        duplicateLoad.errorOrNull?.code == 'already_loaded',
    'duplicate load must return ConflictFailure(already_loaded)',
  );

  final invoked = await service.call(
    id: 'math',
    export: 'echo',
    args: [const FfiI32(7), FfiI64(BigInt.from(99)), const FfiF32(1.5)],
    context: context,
  );
  _expect(invoked.valueOrNull?.length == 3, 'call forwards FfiValue args');
  _expect(fakePort.invokeCount == 1, 'fake port recorded 1 invoke');

  final unloaded = await service.unload(id: 'math', context: context);
  _expect(unloaded.isOk, 'unload returns Ok');
  _expect(
    service.loadedModules(context).valueOrNull?.isEmpty == true,
    'loadedModules is empty after unload',
  );

  // 3. Re-exported platform adapter registration helpers and core types.
  final androidRegistry = FfiRegistry();
  registerAndroidFfiDependencies(
    androidRegistry,
    channel: AndroidFfiChannel(invoke: (_, _) => const {'supported': true}),
  );
  final androidSupported = await androidRegistry.resolve<FfiPort>().isSupported(
    context,
  );
  _expect(androidSupported.valueOrNull == true, 'Android helper re-exported');

  final iosRegistry = FfiRegistry();
  registerIosFfiDependencies(
    iosRegistry,
    channel: IosFfiChannel(invoke: (_, _) => const {'supported': true}),
  );
  final iosSupported = await iosRegistry.resolve<FfiPort>().isSupported(
    context,
  );
  _expect(iosSupported.valueOrNull == true, 'iOS helper re-exported');

  final macosRegistry = FfiRegistry();
  registerMacosFfiDependencies(
    macosRegistry,
    channel: MacosFfiChannel(invoke: (_, _) => const {'supported': true}),
  );
  final macosSupported = await macosRegistry.resolve<FfiPort>().isSupported(
    context,
  );
  _expect(macosSupported.valueOrNull == true, 'macOS helper re-exported');

  // Verify re-exported core & platform_interface vocabulary types.
  final typeRegistry = ZfaTypeRegistry();
  _expect(typeRegistry.typeNames.isEmpty, 'ZfaTypeRegistry reachable');
  const exc = FfiException('codec', 'msg', recoverable: false);
  _expect(exc.toFailure() is UnexpectedFailure, 'FfiException reachable');
  final pluginModule = FfiPluginModule(port: fakePort);
  _expect(pluginModule.id == 'zuraffa_ffi', 'FfiPluginModule reachable');
  _expect(
    AppFailure.timeout(message: 't') is TimeoutFailure,
    'AppFailure union re-exported',
  );

  // Confirm platform_interface symbols not re-exported by zuraffa_ffi.dart
  // remain reachable directly from zuraffa_ffi_platform_interface.
  final directSymbols = <Object>[
    FfiLibrary,
    FfiNativeBuffer,
    NativeFfiPort,
    FfiComputePool,
    ChannelInvoke,
    PlatformErrorMapper,
    PlatformFfiEnvelope,
    PlatformFfiErrorTaxonomy,
  ];
  _expect(
    directSymbols.length == 8,
    'all 8 omitted platform_interface symbols reachable directly',
  );

  // 4. ZuraffaFfiModule lifecycle (stop() irreversibly closes ffiPlatformPorts).
  const appModule = ZuraffaFfiModule();
  _expect(appModule.id == 'zuraffa_ffi_app', 'ZuraffaFfiModule id matches');
  final abortedStart = await appModule.start(abortedContext);
  _expect(
    abortedStart.errorOrNull is TimeoutFailure,
    'ZuraffaFfiModule.start(expired deadline) returns TimeoutFailure',
  );
  final started = await appModule.start(context);
  _expect(started.isOk, 'ZuraffaFfiModule.start(root) returns Ok');

  // Read slot once before stop closes it permanently.
  final cachedPort = ffiPlatformPorts.port;
  _expect(
    identical(ffiPlatformPorts.port, cachedPort),
    'ffiPlatformPorts caches port',
  );
  await appModule.stop();
  _expectThrows<StateError>(
    () => ffiPlatformPorts.port,
    'ffiPlatformPorts.port throws StateError after ZuraffaFfiModule.stop()',
  );
  await appModule.stop(); // idempotent second stop

  stdout.writeln(
    '[WORKAROUND arrrrny/zuraffa_ffi#28] REQ-01: App-Facing FfiService, '
    'registerFfiDependencies & ZuraffaFfiModule (direct import used for 8 '
    'platform_interface symbols omitted from zuraffa_ffi.dart)',
  );
  stdout.writeln('ALL CHECKS PASSED');
}
