import 'package:meta/meta.dart';

enum PillShape {
  capsule,
  tablet,
  softgel;

  static PillShape? byName(String name) {
    for (final value in values) {
      if (value.name == name) return value;
    }
    return null;
  }
}

enum PillColor {
  sage,
  moss,
  terracotta,
  clay,
  sand,
  slate,
  ink,
  blush;

  static PillColor? byName(String name) {
    for (final value in values) {
      if (value.name == name) return value;
    }
    return null;
  }
}

/// One bit per ISO weekday, Monday first. Zero means the time was absent.
int weekdayMask(Iterable<int> days) =>
    days.isEmpty ? 127 : days.fold(0, (mask, day) => mask | (1 << (day - 1)));

@immutable
final class ScheduleChange {
  const ScheduleChange({required this.at, required this.previousWeekdays});

  final DateTime at;
  final int previousWeekdays;

  bool included(int weekday) => previousWeekdays & (1 << (weekday - 1)) != 0;
}

@immutable
final class Medication {
  const Medication({
    required this.id,
    required this.name,
    required this.dosage,
    required this.notes,
    required this.shape,
    required this.color,
    required this.timesMinutes,
    required this.daysOfWeek,
    this.quantity,
    this.refillThreshold,
    this.scheduleChanges = const {},
    this.startsOn,
    this.retiredAt,
  });

  final String id;
  final String name;
  final String dosage;
  final String notes;
  final PillShape shape;
  final PillColor color;
  final List<int> timesMinutes;
  final List<int> daysOfWeek;
  final int? quantity;
  final int? refillThreshold;

  /// Changes per minute of the day, most recent first. Only times changed
  /// by the user have entries. The editor and future alarms use timesMinutes.
  final Map<int, List<ScheduleChange>> scheduleChanges;

  /// First minute doses are expected. Earlier slots count only if logged.
  final DateTime? startsOn;

  /// Populated only by the history query, never by the live cabinet.
  final DateTime? retiredAt;

  bool get tracksPills => quantity != null;

  bool get needsRefill => switch ((quantity, refillThreshold)) {
    (final int remaining, final int threshold) => remaining <= threshold,
    _ => false,
  };

  Medication copyWith({
    String? name,
    String? dosage,
    String? notes,
    PillShape? shape,
    PillColor? color,
    List<int>? timesMinutes,
    List<int>? daysOfWeek,
    int? quantity,
    int? refillThreshold,
    bool clearQuantity = false,
  }) {
    return Medication(
      id: id,
      name: name ?? this.name,
      dosage: dosage ?? this.dosage,
      notes: notes ?? this.notes,
      shape: shape ?? this.shape,
      color: color ?? this.color,
      timesMinutes: timesMinutes ?? this.timesMinutes,
      daysOfWeek: daysOfWeek ?? this.daysOfWeek,
      quantity: clearQuantity ? null : (quantity ?? this.quantity),
      refillThreshold: clearQuantity
          ? null
          : (refillThreshold ?? this.refillThreshold),
      scheduleChanges: scheduleChanges,
      startsOn: startsOn,
      retiredAt: retiredAt,
    );
  }

  const Medication.sample()
    : this(
        id: 'sample',
        name: 'Sample dose',
        dosage: '10 mg',
        notes: 'Test alarm',
        shape: PillShape.capsule,
        color: PillColor.sage,
        timesMinutes: const [480],
        daysOfWeek: const [],
      );
}
