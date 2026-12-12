import 'package:zuraffa_core/zuraffa_core.dart';

import 'ffi_port.dart';

/// The `zuraffa_ffi` composition unit.
///
/// It carries the module lifecycle the v8 kernel drives: a stable [id], the
/// [dependsOn] edges, entity-descriptor registration, and an ordered async
/// [start]/[stop] pair. The port is injected explicitly, so nothing here
/// reaches for a global service locator.
///
/// The kernel's `ZfaModule` contract is not part of the published
/// `zuraffa_core 8.0.0-dev.33` surface yet (it landed upstream after that
/// release), so this class mirrors its shape instead of implementing it. Once
/// the contract is published the `implements ZfaModule` clause can be added
/// without changing any member below.
///
/// [registerDescriptors], [start] and [stop] are placeholders for that
/// kernel-driven lifecycle: the platform-neutral [FfiPort] has no startup or
/// shutdown operation to call, so they carry no behavior yet. The lifecycle
/// contract they must keep is pinned by
/// `test/ffi_plugin_module_test.dart`: a stable [id], the [dependsOn] edges,
/// [start] succeeding, and [stop] being idempotent.
class FfiPluginModule {
  final FfiPort port;

  const FfiPluginModule({required this.port});

  /// Stable unique module identifier.
  String get id => 'zuraffa_ffi';

  /// The ids of modules that must start before this module and stop after it.
  Set<String> get dependsOn => const <String>{};

  /// Phase 1: registers this module's entity descriptors.
  void registerDescriptors(ZfaTypeRegistry registry) {}

  /// Phase 3: async startup after store hydration.
  Future<Result<void, AppFailure>> start(ZfaContext context) async =>
      const Ok<void, AppFailure>(null);

  /// Reverse-order, idempotent shutdown.
  Future<void> stop() async {}
}
