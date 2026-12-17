import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:mamiro/core/app_log.dart';
import 'package:mamiro/core/app_settings.dart';

/// Feedback for a visible alarm, independent of scheduled OS notifications.
final class ForegroundAlarmFeedback {
  static const _tone = MethodChannel('mamiro/alarm_tone');
  bool _toneStarted = false;

  void pulse(AppSettings settings) {
    final ios = defaultTargetPlatform == TargetPlatform.iOS;
    if (settings.sound) {
      _toneStarted = true;
      _dispatch(_tone.invokeMethod<void>('play'), 'alarm.sound');
    } else {
      stop();
    }
    if (settings.vibration) {
      _dispatch(
        ios ? HapticFeedback.vibrate() : HapticFeedback.heavyImpact(),
        'alarm.vibration',
      );
    }
  }

  void stop() {
    if (!_toneStarted) return;
    _toneStarted = false;
    _dispatch(_tone.invokeMethod<void>('stop'), 'alarm.stop');
  }

  void _dispatch(Future<void> action, String operation) {
    unawaited(action.catchError(unexpectedLogger('mamiro.alarm', operation)));
  }
}
