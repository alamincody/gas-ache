import 'models.dart';

/// Pure functions behind the Gas Diary. Times are local wall-clock times.

/// A "service day" starts at 06:00 so that a return at 00:30 counts with the
/// evening before it, not as a separate day.
const int serviceDayStartMinute = 6 * 60;

/// Days with a gas return needed before a pattern is shown.
const int minPatternDays = 5;

/// A report keeps describing the situation for at most this long.
const Duration stateCarriesFor = Duration(hours: 6);

/// An "On" report counts as a return only if gas was reported Low/Off within this time before.
const Duration returnLookback = Duration(hours: 18);

class GasPattern {
  const GasPattern({required this.medianMinute, required this.earliestMinute, required this.latestMinute, required this.days});

  /// Minutes after midnight.
  final int medianMinute;
  final int earliestMinute;
  final int latestMinute;
  final int days;
}

int _serviceMinute(DateTime t) => ((t.hour * 60 + t.minute) - serviceDayStartMinute + 1440) % 1440;

DateTime _serviceDay(DateTime t) {
  final shifted = t.subtract(const Duration(minutes: serviceDayStartMinute));
  return DateTime(shifted.year, shifted.month, shifted.day);
}

/// The first time gas came back on each service day, newest first.
List<DateTime> gasReturns(Iterable<DiaryEvent> events) {
  final gas = events.where((e) => e.utility == Utility.gas).toList()..sort((a, b) => a.at.compareTo(b.at));
  final firstPerDay = <DateTime, DateTime>{};
  for (var i = 1; i < gas.length; i++) {
    final prev = gas[i - 1];
    final cur = gas[i];
    final isReturn = cur.state == ReportState.ache &&
        prev.state != ReportState.ache &&
        cur.at.difference(prev.at) <= returnLookback;
    if (!isReturn) continue;
    firstPerDay.putIfAbsent(_serviceDay(cur.at), () => cur.at);
  }
  final out = firstPerDay.values.toList()..sort((a, b) => b.compareTo(a));
  return out;
}

/// Usual return time over the last [lookbackDays], or null with fewer than [minPatternDays] days.
GasPattern? gasPattern(Iterable<DiaryEvent> events, DateTime now, {int lookbackDays = 7}) {
  final since = now.subtract(Duration(days: lookbackDays));
  final returns = gasReturns(events).where((t) => t.isAfter(since) && !t.isAfter(now)).toList();
  if (returns.length < minPatternDays) return null;
  final minutes = returns.map(_serviceMinute).toList()..sort();
  final mid = minutes.length ~/ 2;
  final median = minutes.length.isOdd ? minutes[mid] : ((minutes[mid - 1] + minutes[mid]) / 2).round();
  int back(int m) => (m + serviceDayStartMinute) % 1440;
  return GasPattern(
    medianMinute: back(median),
    earliestMinute: back(minutes.first),
    latestMinute: back(minutes.last),
    days: returns.length,
  );
}

/// Distinct service days with a return in the lookback, for the progress hint.
int daysWithReturns(Iterable<DiaryEvent> events, DateTime now, {int lookbackDays = 7}) {
  final since = now.subtract(Duration(days: lookbackDays));
  return gasReturns(events).where((t) => t.isAfter(since) && !t.isAfter(now)).length;
}

class Segment {
  const Segment(this.startMinute, this.endMinute, this.state);
  final int startMinute; // inclusive, 0..1440
  final int endMinute; // exclusive
  final DisplayState state;

  @override
  bool operator ==(Object other) =>
      other is Segment && other.startMinute == startMinute && other.endMinute == endMinute && other.state == state;
  @override
  int get hashCode => Object.hash(startMinute, endMinute, state);
  @override
  String toString() => 'Segment($startMinute-$endMinute ${state.name})';
}

/// What the person's own reports say about one calendar day, as coloured
/// segments from 00:00 to 24:00. Gaps are "unknown". Future time is "unknown".
List<Segment> daySegments(Iterable<DiaryEvent> events, DateTime day, DateTime now, {Utility utility = Utility.gas}) {
  final dayStart = DateTime(day.year, day.month, day.day);
  final dayEnd = DateTime(day.year, day.month, day.day + 1);
  final sorted = events.where((e) => e.utility == utility).toList()..sort((a, b) => a.at.compareTo(b.at));

  int minuteOf(DateTime t) {
    if (!t.isAfter(dayStart)) return 0;
    if (!t.isBefore(dayEnd)) return 1440;
    return t.difference(dayStart).inMinutes;
  }

  final raw = <Segment>[];
  for (var i = 0; i < sorted.length; i++) {
    final e = sorted[i];
    var end = e.at.add(stateCarriesFor);
    if (i + 1 < sorted.length && sorted[i + 1].at.isBefore(end)) end = sorted[i + 1].at;
    if (end.isAfter(now)) end = now;
    if (!end.isAfter(dayStart) || !e.at.isBefore(dayEnd) || !end.isAfter(e.at)) continue;
    final s = minuteOf(e.at), en = minuteOf(end);
    if (en > s) raw.add(Segment(s, en, e.state.display));
  }

  // Fill gaps with unknown and merge neighbours of the same state.
  final out = <Segment>[];
  var cursor = 0;
  void push(Segment seg) {
    if (out.isNotEmpty && out.last.state == seg.state && out.last.endMinute == seg.startMinute) {
      out[out.length - 1] = Segment(out.last.startMinute, seg.endMinute, seg.state);
    } else {
      out.add(seg);
    }
  }

  for (final seg in raw) {
    if (seg.startMinute > cursor) push(Segment(cursor, seg.startMinute, DisplayState.unknown));
    push(seg);
    cursor = seg.endMinute;
  }
  if (cursor < 1440) push(Segment(cursor, 1440, DisplayState.unknown));
  return out;
}

/// Keeps the diary small: drops events older than [keepDays] and caps the count.
List<DiaryEvent> pruneDiary(List<DiaryEvent> events, DateTime now, {int keepDays = 120, int maxEvents = 3000}) {
  final cutoff = now.subtract(Duration(days: keepDays));
  final kept = events.where((e) => e.at.isAfter(cutoff)).toList()..sort((a, b) => a.at.compareTo(b.at));
  return kept.length > maxEvents ? kept.sublist(kept.length - maxEvents) : kept;
}
