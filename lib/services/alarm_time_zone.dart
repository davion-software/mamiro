import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as data;
import 'package:timezone/timezone.dart' as tz;
import 'package:mamiro/core/app_log.dart';

bool _initialized = false;

/// Resolve the device's IANA zone on each sync, including background actions.
/// A UTC fallback keeps the next instant correct if a device reports an alias
/// missing from the bundled database. The next sync retries the lookup.
Future<tz.Location> deviceAlarmZone() async {
  try {
    final zone = await FlutterTimezone.getLocalTimezone();
    if (!_initialized) {
      data.initializeTimeZones();
      _initialized = true;
    }
    return tz.getLocation(zone.identifier);
  } on Object catch (error, stack) {
    logUnexpected('mamiro.alarms', 'alarms.time_zone', error, stack);
    return tz.UTC;
  }
}
