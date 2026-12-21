import 'package:test/test.dart';
import 'package:zuraffa_core/testing.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_ffi_platform_interface/zuraffa_ffi_platform_interface.dart';

/// The conformance subject for the contract package itself.
///
/// The suite drives the [FfiPort] contract through [FfiPluginModule], with a
/// probe port that reports the one resource it holds until it is disposed.
final class _FfiConformanceSubject implements ZfaPlatformConformanceSubject {
  final _ProbePort port = _ProbePort();

  @override
  late final FfiPluginModule module = FfiPluginModule(port: port);

  @override
  String get name => 'zuraffa_ffi_platform_interface';

  @override
  ZfaContext liveContext() => ZfaContext.root();

  @override
  ZfaContext cancelledContext() {
    final cancellation = CancellationToken();
    cancellation.cancel();
    return ZfaContext.root(cancellation: cancellation);
  }

  @override
  Future<Result<Object?, AppFailure>> invoke(ZfaContext context) =>
      port.isSupported(context);

  @override
  Map<Object, String> get platformErrors => <Object, String>{
    ArgumentError('bad native argument'): zfaPlatformNativeErrorCode,
    MissingPluginException(): zfaPlatformMissingPluginCode,
  };

  @override
  ZfaPlatformPort? registerWith() {
    ffiPlatformPorts.register(port);
    addTearDown(ffiPlatformPorts.resetForTesting);
    return port;
  }

  @override
  int get liveResourceCount => port.liveResources;
}

/// The error shape a federated implementation raises when no OS package is
/// registered: the mapper classifies it by its runtime type name.
final class MissingPluginException implements Exception {
  @override
  String toString() => 'MissingPluginException(no implementation registered)';
}

/// A conforming [FfiPort]: it answers the context guard, holds one resource
/// until [dispose], and releases it exactly once.
final class _ProbePort implements FfiPort {
  int liveResources = 1;
  bool _disposed = false;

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
    return const Ok<List<FfiValue>, AppFailure>(<FfiValue>[]);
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
    if (_disposed) return;
    _disposed = true;
    liveResources = 0;
  }
}

void main() {
  ZfaPlatformConformanceSuite(
    harness: ZfaConformanceHarness(
      group: group,
      test: test,
      expectEqual: expect,
      fail: fail,
      addTearDown: addTearDown,
    ),
    subject: _FfiConformanceSubject(),
  ).run();
}
