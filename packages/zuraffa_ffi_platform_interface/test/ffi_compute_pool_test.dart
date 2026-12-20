import 'dart:async';
import 'dart:io';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_ffi_platform_interface/zuraffa_ffi_platform_interface.dart';

int? _mainIsolateMarker;

int? _readMarker(int _) => _mainIsolateMarker;

int _double(int value) => value * 2;

int _throwOnZero(int value) =>
    value == 0 ? throw StateError('zero is not allowed') : value;

int _sleep(int milliseconds) {
  sleep(Duration(milliseconds: milliseconds));
  return milliseconds;
}

void main() {
  group('FfiComputePool', () {
    test('is the kernel ZfaComputePool', () {
      expect(const FfiComputePool(), isA<ZfaComputePool>());
    });

    test('runs the work on another isolate, not the caller', () async {
      _mainIsolateMarker = 7;

      final result = await const FfiComputePool().run(0, _readMarker);

      expect(result.valueOrNull, isNull);
    });

    test('answers the work result', () async {
      final result = await const FfiComputePool().run(21, _double);

      expect(result.valueOrNull, 42);
    });

    test('adopts the upstream ZfaComputePool contract', () async {
      const ZfaComputePool pool = FfiComputePool();

      final result = await pool.run(21, _double);

      expect(result.valueOrNull, 42);
    });

    test('a throwing work callback is normalized to a typed failure', () async {
      final result = await const FfiComputePool().run(0, _throwOnZero);

      expect(result.isErr, isTrue);
      expect(result.errorOrNull, isA<UnexpectedFailure>());
    });

    test('a cancelled context never runs the work', () async {
      final cancellation = CancellationToken()..cancel('operator stopped it');
      final context = ZfaContext.root(cancellation: cancellation);
      var ran = false;

      final result = await const FfiComputePool().run(1, (value) {
        ran = true;
        return value;
      }, context: context);

      expect(ran, isFalse);
      expect(result.errorOrNull, isA<CancelledFailure>());
    });

    test('an expired deadline never runs the work', () async {
      final context = ZfaContext.root(
        deadline: DateTime.now().subtract(const Duration(seconds: 1)),
      );

      final result = await const FfiComputePool().run(
        1,
        _double,
        context: context,
      );

      expect(result.errorOrNull, isA<TimeoutFailure>());
    });

    test('a deadline that elapses while the work runs answers the typed '
        'timeout', () async {
      final context = ZfaContext.root(
        deadline: DateTime.now().add(const Duration(milliseconds: 100)),
      );
      final watch = Stopwatch()..start();

      final result = await const FfiComputePool().run(
        2000,
        _sleep,
        context: context,
      );
      watch.stop();

      expect(result.errorOrNull, isA<TimeoutFailure>());
      expect(watch.elapsed, lessThan(const Duration(seconds: 1)));
    });

    test('cancelling while the work runs answers the typed abort', () async {
      final cancellation = CancellationToken();
      final context = ZfaContext.root(cancellation: cancellation);

      final pending = const FfiComputePool().run(400, _sleep, context: context);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      cancellation.cancel('operator stopped it');
      final result = await pending;

      expect(result.errorOrNull, isA<CancelledFailure>());
    });

    test('the deadline watcher is cancelled once the work settles', () async {
      final timers = <Timer>[];
      await runZoned(
        () async {
          final context = ZfaContext.root(
            deadline: DateTime.now().add(const Duration(seconds: 3)),
          );

          final result = await const FfiComputePool().run(
            21,
            _double,
            context: context,
          );

          expect(result.valueOrNull, 42);
        },
        zoneSpecification: ZoneSpecification(
          createTimer: (self, parent, zone, duration, callback) {
            final timer = parent.createTimer(zone, duration, callback);
            timers.add(timer);
            return timer;
          },
        ),
      );

      // The deadline watcher must not outlive the answer: a pending timer
      // keeps the Dart VM alive for the rest of the deadline.
      expect(timers, isNotEmpty);
      expect(timers.where((timer) => timer.isActive), isEmpty);
    });
  });
}
