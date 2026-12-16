import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_ffi_platform/zuraffa_ffi_platform.dart';

/// Facade over the [FfiPort]: owns the compiled-module registry
/// and turns lifecycle mistakes (double compile, call-before-compile)
/// into typed failures before they reach the platform.
class FfiService {
  final FfiPort port;
  final Map<String, FfiModule> _modules = {};

  FfiService({required this.port});

  /// The compiled modules currently held by this service.
  Set<String> get loadedModules => Set.unmodifiable(_modules.keys);

  Future<Result<bool, AppFailure>> supported(ZfaContext context) =>
      port.isSupported(context);

  Future<Result<FfiModule, AppFailure>> load({
    required String id,
    String? libraryPath,
    required ZfaContext context,
  }) async {
    if (_modules.containsKey(id)) {
      return Err(
        AppFailure.conflict(
          message: 'Module "$id" is already compiled — unload it first.',
          code: 'already_loaded',
        ),
      );
    }
    final result = await port.load(
      id: id,
      libraryPath: libraryPath,
      context: context,
    );
    return result.map((module) {
      _modules[id] = module;
      return module;
    });
  }

  Future<Result<List<FfiValue>, AppFailure>> call({
    required String id,
    required String export,
    List<FfiValue> args = const [],
    required ZfaContext context,
  }) {
    final failure = _requireCompiled(id);
    if (failure != null) {
      return Future<Result<List<FfiValue>, AppFailure>>.value(Err(failure));
    }
    return port.invoke(id: id, export: export, args: args, context: context);
  }

  Future<Result<void, AppFailure>> unload({
    required String id,
    required ZfaContext context,
  }) async {
    final failure = _requireCompiled(id);
    if (failure != null) return Err(failure);
    final result = await port.unload(id: id, context: context);
    if (result.isErr) return Err(result.errorOrNull!);
    _modules.remove(id);
    return const Ok<void, AppFailure>(null);
  }

  AppFailure? _requireCompiled(String id) {
    if (_modules.containsKey(id)) return null;
    return AppFailure.notFound(
      message: 'Module "$id" is not compiled — call compile() first.',
      code: 'not_loaded',
    );
  }
}

/// A port placeholder registered when no platform adapter was wired:
/// every operation surfaces the typed `port_not_wired` failure instead of
/// a null dereference at resolve time.
class _UnwiredFfiPort implements FfiPort {
  const _UnwiredFfiPort();

  AppFailure _unwired() => AppFailure.unexpected(
    message:
        'No FfiPort was registered — wire the platform adapter '
        'for the running platform before resolving FfiService.',
    code: 'port_not_wired',
  );

  @override
  Future<Result<bool, AppFailure>> isSupported(ZfaContext context) async =>
      Err(_unwired());

  @override
  Future<Result<FfiModule, AppFailure>> load({
    required String id,
    String? libraryPath,
    required ZfaContext context,
  }) async => Err(_unwired());

  @override
  Future<Result<List<FfiValue>, AppFailure>> invoke({
    required String id,
    required String export,
    List<FfiValue> args = const [],
    required ZfaContext context,
  }) async => Err(_unwired());

  @override
  Future<Result<void, AppFailure>> unload({
    required String id,
    required ZfaContext context,
  }) async => Err(_unwired());

  @override
  Future<void> dispose() async {}
}

/// Registers the zuraffa_ffi stack onto [registry]: the [FfiPort] is
/// normally supplied by the platform adapter package for the running
/// platform (e.g. `registerAndroidFfiDependencies`). Without a
/// port the service resolves over the unwired placeholder and surfaces
/// typed `port_not_wired` failures.
void registerFfiDependencies(FfiRegistry registry, {FfiPort? port}) {
  registry.register<FfiService>(
    FfiService(port: port ?? const _UnwiredFfiPort()),
  );
}
