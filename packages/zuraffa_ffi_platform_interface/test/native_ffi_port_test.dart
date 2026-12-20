import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_ffi_platform_interface/zuraffa_ffi_platform_interface.dart';

void main() {
  final context = ZfaContext.root();

  group('NativeFfiPort', () {
    test('adopts the upstream ZfaPlatformPort contract', () async {
      final ZfaPlatformPort port = NativeFfiPort();

      await port.dispose();
      await port.dispose();
    });

    test('isSupported answers true for a live context', () async {
      final port = NativeFfiPort();
      addTearDown(port.dispose);

      final result = await port.isSupported(context);

      expect(result.valueOrNull, isTrue);
    });

    test('isSupported surfaces the context abort', () async {
      final port = NativeFfiPort();
      addTearDown(port.dispose);
      final cancellation = CancellationToken()..cancel('stop');

      final result = await port.isSupported(
        ZfaContext.root(cancellation: cancellation),
      );

      expect(result.errorOrNull, isA<CancelledFailure>());
    });

    test(
      'loading the same id twice is a typed already_loaded failure',
      () async {
        final port = NativeFfiPort();
        addTearDown(port.dispose);
        await port.load(id: 'libc', context: context);

        final result = await port.load(id: 'libc', context: context);

        expect(result.errorOrNull!.code, 'already_loaded');
      },
    );

    test('unloading an unknown id is a typed not_loaded failure', () async {
      final port = NativeFfiPort();
      addTearDown(port.dispose);

      final result = await port.unload(id: 'missing', context: context);

      expect(result.errorOrNull!.code, 'not_loaded');
    });

    test('loads the process image and invokes a real libc function', () async {
      final port = NativeFfiPort();
      addTearDown(port.dispose);

      expect((await port.load(id: 'libc', context: context)).isOk, isTrue);
      final result = await port.invoke(
        id: 'libc',
        export: 'abs',
        args: const [FfiI32(-7)],
        context: context,
      );

      expect((result.valueOrNull!.single as FfiI32).value, 7);
    });

    test('a no-argument symbol answers as i32', () async {
      final port = NativeFfiPort();
      addTearDown(port.dispose);
      await port.load(id: 'libc', context: context);

      final result = await port.invoke(
        id: 'libc',
        export: 'getpid',
        context: context,
      );

      expect((result.valueOrNull!.single as FfiI32).value, greaterThan(0));
    });

    test('an i64 symbol keeps its 64-bit width', () async {
      final port = NativeFfiPort();
      addTearDown(port.dispose);
      await port.load(id: 'libc', context: context);

      final result = await port.invoke(
        id: 'libc',
        export: 'labs',
        args: [FfiI64(BigInt.from(-5))],
        context: context,
      );

      expect((result.valueOrNull!.single as FfiI64).value, BigInt.from(5));
    });

    test('an unsupported argument shape is a typed failure', () async {
      final port = NativeFfiPort();
      addTearDown(port.dispose);
      await port.load(id: 'libc', context: context);

      final result = await port.invoke(
        id: 'libc',
        export: 'abs',
        args: [FfiI32(1), FfiI64(BigInt.one)],
        context: context,
      );

      expect(result.errorOrNull!.code, 'unsupported_signature');
    });

    test('invoking an unloaded id is a typed not_loaded failure', () async {
      final port = NativeFfiPort();
      addTearDown(port.dispose);

      final result = await port.invoke(
        id: 'missing',
        export: 'abs',
        context: context,
      );

      expect(result.errorOrNull!.code, 'not_loaded');
    });

    test('unload releases the library and further calls fail typed', () async {
      final port = NativeFfiPort();
      addTearDown(port.dispose);
      await port.load(id: 'libc', context: context);

      expect((await port.unload(id: 'libc', context: context)).isOk, isTrue);
      final result = await port.invoke(
        id: 'libc',
        export: 'abs',
        args: const [FfiI32(-1)],
        context: context,
      );

      expect(result.errorOrNull!.code, 'not_loaded');
    });

    test('a missing library path is a typed failure', () async {
      final port = NativeFfiPort();
      addTearDown(port.dispose);

      final result = await port.load(
        id: 'missing',
        libraryPath: '/no/such/libzuraffa_ffi.so',
        context: context,
      );

      expect(result.errorOrNull!.code, 'library_not_found');
    });

    test('a cancelled context never reaches the loader', () async {
      final port = NativeFfiPort();
      addTearDown(port.dispose);
      final cancellation = CancellationToken()..cancel('stop');

      final result = await port.load(
        id: 'libc',
        libraryPath: '/no/such/libzuraffa_ffi.so',
        context: ZfaContext.root(cancellation: cancellation),
      );

      expect(result.errorOrNull, isA<CancelledFailure>());
    });

    test('dispose unloads every library and is idempotent', () async {
      final port = NativeFfiPort();
      await port.load(id: 'libc', context: context);

      await port.dispose();
      await port.dispose();

      final result = await port.invoke(
        id: 'libc',
        export: 'abs',
        args: const [FfiI32(-1)],
        context: context,
      );
      expect(result.errorOrNull!.code, 'not_loaded');
    });
  });
}
