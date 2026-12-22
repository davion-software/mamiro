import 'package:meta/meta.dart';
import 'package:mamiro/core/dose_slot.dart';

/// Doses that share a scheduled time.
@immutable
final class SlotGroup {
  SlotGroup._(List<DoseSlot> batch)
    : time = batch.first.scheduledAt,
      slots = List.unmodifiable(batch);

  final DateTime time;
  final List<DoseSlot> slots;
}

/// Groups consecutive doses from a schedule sorted by time.
List<SlotGroup> groupByTime(Iterable<DoseSlot> slots) {
  final batches = <List<DoseSlot>>[];
  for (final slot in slots) {
    if (batches.isEmpty || batches.last.first.scheduledAt != slot.scheduledAt) {
      batches.add([]);
    }
    batches.last.add(slot);
  }
  return [for (final batch in batches) SlotGroup._(batch)];
}
