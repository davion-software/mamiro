import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mamiro/services/serial_queue.dart';

void main() {
  test('a task starts only after the earlier one has settled', () async {
    final queue = SerialQueue('test.queue');
    final log = <String>[];
    final gate = Completer<void>();

    final first = queue.run(() async {
      log.add('first start');
      await gate.future;
      log.add('first end');
    });
    final second = queue.run(() async => log.add('second'));
    await pumpEventQueue();
    expect(log, ['first start']);

    gate.complete();
    await Future.wait([first, second]);
    expect(log, ['first start', 'first end', 'second']);
  });

  test('a failed task reports its error and does not block the next', () {
    final queue = SerialQueue('test.queue');
    final failed = queue.run(() async => throw StateError('boom'));
    final next = queue.run(() async {});

    return Future.wait([
      expectLater(failed, throwsStateError),
      expectLater(next, completes),
    ]);
  });
}
