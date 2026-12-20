import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_ffi_platform_interface/zuraffa_ffi_platform_interface.dart';

/// Facade over the [FfiPort]: owns the loaded-module registry
/// and turns lifecycle mistakes (double load, call-before-load)
/// into typed failures before they reach the platform.
class FfiService {
  final FfiPort port;
  final Map<String, FfiModule> _modules = {};

  FfiService({required this.port});

  /// The loaded modules currently held by this service.
  ///
  /// A boundary read like every other member of this facade: it takes the
  /// ambient [ZfaContext] last and answers a typed [Result], so an aborted
  /// context surfaces as a failure instead of a silent value.
  Result<Set<String>, AppFailure> loadedModules(ZfaContext context) {
    final abort = context.abortFailure;
    if (abort != null) return Err<Set<String>, AppFailure>(abort);
    return Ok<Set<String>, AppFailure>(Set.unmodifiable(_modules.keys));
  }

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
          message: 'Module "$id" is already loaded — unload it first.',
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
    final failure = _requireLoaded(id);
    if (failure != null) {
      return Future<Result<List<FfiValue>, AppFailure>>.value(Err(failure));
    }
    return port.invoke(id: id, export: export, args: args, context: context);
  }

  Future<Result<void, AppFailure>> unload({
    required String id,
    required ZfaContext context,
  }) async {
    final failure = _requireLoaded(id);
    if (failure != null) return Err(failure);
    final result = await port.unload(id: id, context: context);
    if (result.isErr) return Err(result.errorOrNull!);
    _modules.remove(id);
    return const Ok<void, AppFailure>(null);
  }

  AppFailure? _requireLoaded(String id) {
    if (_modules.containsKey(id)) return null;
    return AppFailure.notFound(
      message: 'Module "$id" is not loaded — call load() first.',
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
