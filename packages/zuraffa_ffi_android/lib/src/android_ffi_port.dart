import 'dart:typed_data';

import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_ffi_platform/zuraffa_ffi_platform.dart';

import 'android_ffi_channel.dart';

/// Android [FfiPort] over the typed
/// [AndroidFfiChannel].
class AndroidFfiPort implements FfiPort {
  final AndroidFfiChannel channel;

  const AndroidFfiPort({required this.channel});

  @override
  Future<Result<bool, AppFailure>> isSupported(ZfaContext context) async {
    final result = await channel.call('isSupported', const {});
    return result.map((payload) => payload?['supported'] == true);
  }

  @override
  Future<Result<FfiModule, AppFailure>> compile({
    required String id,
    required Uint8List bytes,
    required ZfaContext context,
  }) async {
    final result = await channel.call('compile', {'id': id, 'bytes': bytes});
    return result.map(
      (payload) => FfiModule(
        id: id,
        byteLength:
            (payload?['byteLength'] as num?)?.toInt() ?? bytes.lengthInBytes,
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
    });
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
    final result = await channel.call('unload', {'id': id});
    if (result.isErr) return Err(result.errorOrNull!);
    return const Ok<void, AppFailure>(null);
  }
}
