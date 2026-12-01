import '../data/models.dart';

/// Locale-aware formatting without the intl package, so Bangla output is
/// exactly what we want (Bangla digits, part-of-day words).
abstract final class Fmt {
  static const _bnDigits = ['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];

  static const _bnMonths = [
    'জানুয়ারি', 'ফেব্রুয়ারি', 'মার্চ', 'এপ্রিল', 'মে', 'জুন',
    'জুলাই', 'আগস্ট', 'সেপ্টেম্বর', 'অক্টোবর', 'নভেম্বর', 'ডিসেম্বর',
  ];
  static const _enMonths = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  static const _bnWeekdays = ['সোম', 'মঙ্গল', 'বুধ', 'বৃহস্পতি', 'শুক্র', 'শনি', 'রবি'];
  static const _enWeekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  /// Replaces ASCII digits with Bangla digits when [lang] is Bangla.
  static String digits(Object value, Lang lang) {
    final text = value.toString();
    if (lang == Lang.en) return text;
    final out = StringBuffer();
    for (final unit in text.codeUnits) {
      if (unit >= 0x30 && unit <= 0x39) {
        out.write(_bnDigits[unit - 0x30]);
      } else {
        out.writeCharCode(unit);
      }
    }
    return out.toString();
  }

  /// Bangla part-of-day word for an hour (0-23).
  static String bnPartOfDay(int hour) {
    if (hour >= 4 && hour < 6) return 'ভোর';
    if (hour >= 6 && hour < 12) return 'সকাল';
    if (hour >= 12 && hour < 15) return 'দুপুর';
    if (hour >= 15 && hour < 18) return 'বিকেল';
    if (hour >= 18 && hour < 20) return 'সন্ধ্যা';
    return 'রাত';
  }

  /// Clock time from minutes after midnight: "10:30 pm" / "রাত ১০:৩০".
  static String clockMinutes(int minutesOfDay, Lang lang) {
    final m = ((minutesOfDay % 1440) + 1440) % 1440;
    final hour = m ~/ 60;
    final minute = m % 60;
    final h12 = hour % 12 == 0 ? 12 : hour % 12;
    final mm = minute.toString().padLeft(2, '0');
    if (lang == Lang.bn) return '${bnPartOfDay(hour)} ${digits('$h12:$mm', lang)}';
    return '$h12:$mm ${hour < 12 ? 'am' : 'pm'}';
  }

  static String clock(DateTime t, Lang lang) => clockMinutes(t.hour * 60 + t.minute, lang);

  /// "1 Dec" / "১ ডিসেম্বর".
  static String dayMonth(DateTime t, Lang lang) =>
      lang == Lang.bn ? '${digits(t.day, lang)} ${_bnMonths[t.month - 1]}' : '${t.day} ${_enMonths[t.month - 1]}';

  static String weekday(DateTime t, Lang lang) => (lang == Lang.bn ? _bnWeekdays : _enWeekdays)[t.weekday - 1];

  /// "Mon 1 Dec, 10:30 pm".
  static String dateTime(DateTime t, Lang lang) => '${weekday(t, lang)} ${dayMonth(t, lang)}, ${clock(t, lang)}';

  /// "just now", "5 min ago", "2 h ago", "3 days ago".
  static String ago(DateTime t, DateTime now, Lang lang) {
    final d = now.difference(t);
    if (d.inSeconds < 60) return lang == Lang.bn ? 'এইমাত্র' : 'just now';
    if (d.inMinutes < 60) return lang == Lang.bn ? '${digits(d.inMinutes, lang)} মিনিট আগে' : '${d.inMinutes} min ago';
    if (d.inHours < 24) return lang == Lang.bn ? '${digits(d.inHours, lang)} ঘণ্টা আগে' : '${d.inHours} h ago';
    final days = d.inDays;
    if (lang == Lang.bn) return '${digits(days, lang)} দিন আগে';
    return days == 1 ? '1 day ago' : '$days days ago';
  }
}
