import 'dart:async';
import 'dart:isolate';

import 'package:zuraffa_core/zuraffa_core.dart';

/// Off-main-isolate execution for work that would starve the caller's isolate.
///
/// This class mirrors the `ZfaComputePool` contract of
/// [zuraffa_core#349](https://github.com/arrrrny/zuraffa_core/issues/349),
/// which is merged but has no published release yet: [run] takes the input and
/// the pure function that consumes it, and the [ZfaContext] is honoured before
/// the work starts and while it is in flight. Once the contract is published
/// the class adopts it without changing any member here.
///
/// [work] and [input] cross an isolate boundary, so both must be sendable:
/// a top-level or static function, or a closure that captures only sendable
/// values.
final class FfiComputePool {
  const FfiComputePool();

  /// Runs [work] over [input] on another isolate and answers its typed
  /// outcome.
  ///
  /// A context that is already done (cancelled, past its deadline, or out of
  /// budget) answers `Err` carrying [ZfaContext.abortFailure] and [work] never
  /// runs. A live context lets the caller observe cancellation and the
  /// deadline while the work runs: the answer is the abort, and the isolate
  /// keeps running to completion because native work is not preemptible.
  Future<Result<O, AppFailure>> run<I, O>(
    I input,
    O Function(I) work, {
    ZfaContext? context,
  }) async {
    final preAbort = context?.abortFailure;
    if (preAbort != null) {
      return Err<O, AppFailure>(preAbort);
    }
    final workResult = _runOnIsolate(input, work);
    if (context == null) return workResult;

    final aborts = <Future<Result<O, AppFailure>>>[
      context.cancellation.onCancel.then(
        (_) => Err<O, AppFailure>(
          AppFailure.cancelled(
            message:
                context.cancellation.reason?.toString() ??
                'Operation cancelled',
          ),
        ),
      ),
    ];
    final deadline = context.deadline;
    Timer? deadlineTimer;
    if (deadline != null) {
      final remaining = deadline.difference(context.clock.now);
      final expired = Completer<Result<O, AppFailure>>();
      deadlineTimer = Timer(remaining, () {
        if (!expired.isCompleted) {
          expired.complete(
            Err<O, AppFailure>(
              AppFailure.timeout(message: 'Deadline exceeded'),
            ),
          );
        }
      });
      aborts.add(expired.future);
    }
    try {
      return await Future.any(<Future<Result<O, AppFailure>>>[
        workResult,
        ...aborts,
      ]);
    } finally {
      // A pending timer would keep the VM (and a CLI embedding this pool)
      // alive until the deadline even though the answer is already in.
      deadlineTimer?.cancel();
    }
  }

  Future<Result<O, AppFailure>> _runOnIsolate<I, O>(
    I input,
    O Function(I) work,
  ) async {
    try {
      return Ok<O, AppFailure>(await Isolate.run(() => work(input)));
    } on Object catch (error, stackTrace) {
      return Err<O, AppFailure>(AppFailure.from(error, stackTrace));
    }
  }
}
