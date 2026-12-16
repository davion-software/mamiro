import 'package:mamiro/core/app_log.dart';

/// Runs tasks one after another, so OS alarm cancels and schedules from
/// different callers never interleave.
final class SerialQueue {
  SerialQueue(this._operation);

  final String _operation;
  Future<void> _tail = Future.value();

  /// Starts [task] once every earlier task has settled. The returned future
  /// completes with [task]'s own result, error included.
  Future<void> run(Future<void> Function() task) {
    final next = _tail.then((_) => task());
    // A failed task must not wedge every later task behind it.
    _tail = next.catchError(unexpectedLogger('mamiro.alarms', _operation));
    return next;
  }
}
