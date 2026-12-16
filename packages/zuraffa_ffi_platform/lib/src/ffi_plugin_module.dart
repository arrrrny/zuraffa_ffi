import 'package:zuraffa_core/zuraffa_core.dart';

import 'ffi_port.dart';

/// The `zuraffa_ffi` composition unit.
///
/// It is the v8 kernel's [ZfaModule]: a stable [id], the [dependsOn] edges,
/// entity-descriptor registration, bootstrap configuration, and an ordered
/// async [start]/[stop] pair. The port is injected explicitly, so nothing here
/// reaches for a global service locator.
///
/// [start] is a cooperative checkpoint: a context that is already cancelled,
/// past its deadline, or out of budget answers its typed abort instead of
/// starting. [stop] is the reverse-order teardown the kernel drives, and it is
/// where the native libraries are unloaded: it releases the port exactly once,
/// tolerates a partial [start], and never throws.
class FfiPluginModule extends ZfaModule {
  final FfiPort port;

  FfiPluginModule({required this.port});

  bool _stopped = false;

  /// Stable unique module identifier.
  @override
  String get id => 'zuraffa_ffi';

  /// The ids of modules that must start before this module and stop after it.
  @override
  Set<String> get dependsOn => const <String>{};

  /// Phase 1: registers this module's entity descriptors.
  @override
  void registerDescriptors(ZfaTypeRegistry registry) {}

  /// Phase 2: contributes adapters, classifiers and reactions to [builder].
  @override
  void configure(ZfaBootstrapBuilder builder) {}

  /// Phase 3: async startup after store hydration.
  @override
  Future<Result<void, AppFailure>> start(ZfaContext context) async {
    final abort = context.abortFailure;
    if (abort != null) return Err<void, AppFailure>(abort);
    return const Ok<void, AppFailure>(null);
  }

  /// Reverse-order, idempotent shutdown: unloads every native library.
  @override
  Future<void> stop() async {
    if (_stopped) return;
    _stopped = true;
    await port.dispose();
  }
}
