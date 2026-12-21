import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_ffi_platform_interface/zuraffa_ffi_platform_interface.dart';

import 'android_ffi_channel.dart';

/// Android [FfiPort] over the typed
/// [AndroidFfiChannel].
class AndroidFfiPort implements FfiPort {
  final AndroidFfiChannel channel;

  AndroidFfiPort({required this.channel});

  bool _disposed = false;

  @override
  Future<Result<bool, AppFailure>> isSupported(ZfaContext context) async {
    final result = await channel.call(
      'isSupported',
      const {},
      context: context,
    );
    return result.map((payload) => payload?['supported'] == true);
  }

  @override
  Future<Result<FfiModule, AppFailure>> load({
    required String id,
    String? libraryPath,
    required ZfaContext context,
  }) async {
    final result = await channel.call('load', {
      'id': id,
      'libraryPath': libraryPath,
    }, context: context);
    return result.map(
      (payload) => FfiModule(
        id: id,
        byteLength: (payload?['byteLength'] as num?)?.toInt() ?? 0,
      ),
    );
  }

  @override
  Future<Result<List<FfiValue>, AppFailure>> invoke({
    required String id,
    required String export,
    List<FfiValue> args = const [],
    required ZfaContext context,
  }) async {
    final result = await channel.call('invoke', {
      'id': id,
      'export': export,
      'args': [for (final arg in args) arg.encode()],
    }, context: context);
    return result.flatMap((payload) {
      final values = payload?['values'];
      if (values is! List) {
        return Err<List<FfiValue>, AppFailure>(
          AppFailure.unexpected(
            message: 'The invoke result carried no value list.',
            code: 'malformed_response',
          ),
        );
      }
      try {
        return Ok<List<FfiValue>, AppFailure>([
          for (final raw in values) FfiValue.decode(raw),
        ]);
      } on FfiException catch (error) {
        return Err<List<FfiValue>, AppFailure>(error.toFailure());
      }
    });
  }

  @override
  Future<Result<void, AppFailure>> unload({
    required String id,
    required ZfaContext context,
  }) async {
    final result = await channel.call('unload', {'id': id}, context: context);
    if (result.isErr) return Err(result.errorOrNull!);
    return const Ok<void, AppFailure>(null);
  }

  /// Releases the native side exactly once; a teardown never throws.
  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    try {
      await channel.call('dispose', const {});
    } on Object {
      // The platform is already gone; there is nothing left to release.
    }
  }
}
