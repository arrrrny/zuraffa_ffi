import 'package:test/test.dart';
import 'package:zuraffa_ffi_platform_interface/zuraffa_ffi_platform_interface.dart';

void main() {
  group('FfiRegistry', () {
    test('resolves what was registered', () {
      final registry = FfiRegistry()..register<String>('wired');

      expect(registry.isRegistered<String>(), isTrue);
      expect(registry.resolve<String>(), 'wired');
    });

    test('duplicate registration fails fast', () {
      final registry = FfiRegistry()..register<String>('first');

      expect(
        () => registry.register<String>('second'),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('String'),
          ),
        ),
      );
      expect(registry.resolve<String>(), 'first');
    });

    test('resolving an unregistered type is a StateError', () {
      expect(() => FfiRegistry().resolve<String>(), throwsStateError);
    });

    test('unregister and reset drop registrations', () {
      final registry = FfiRegistry()
        ..register<String>('a')
        ..register<int>(1);

      registry.unregister<String>();
      expect(registry.isRegistered<String>(), isFalse);

      registry.reset();
      expect(registry.isRegistered<int>(), isFalse);
    });
  });
}
