import 'models.dart';

/// One slot of the 24-hour area timeline.
class HourSlot {
  const HourSlot({required this.start, required this.state, required this.reports});
  final DateTime start; // local time, on the hour
  final DisplayState state;
  final int reports;
}

/// Most-reported state in a bucket. Ties go to the worse state, so the
/// timeline never paints a contested hour as fine.
DisplayState dominantState(Map<ReportState, int> counts) {
  ReportState? best;
  var bestCount = 0;
  for (final s in const [ReportState.nai, ReportState.low, ReportState.ache]) {
    final c = counts[s] ?? 0;
    if (c > bestCount) {
      best = s;
      bestCount = c;
    }
  }
  return best?.display ?? DisplayState.unknown;
}

/// Builds exactly 24 hourly slots ending with the current hour.
List<HourSlot> last24Hours(List<HourBucket> buckets, Utility utility, DateTime now) {
  final currentHour = DateTime(now.year, now.month, now.day, now.hour);
  final byHour = <int, HourBucket>{
    for (final b in buckets) b.hourStart.toUtc().millisecondsSinceEpoch ~/ Duration.millisecondsPerHour: b,
  };
  return List.generate(24, (i) {
    final start = currentHour.subtract(Duration(hours: 23 - i));
    final key = start.toUtc().millisecondsSinceEpoch ~/ Duration.millisecondsPerHour;
    final counts = byHour[key]?.of(utility) ?? const <ReportState, int>{};
    final total = counts.values.fold<int>(0, (a, b) => a + b);
    return HourSlot(start: start, state: dominantState(counts), reports: total);
  });
}
