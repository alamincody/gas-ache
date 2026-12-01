import 'package:flutter/widgets.dart';

import '../data/models.dart';
import 'format.dart';

/// All user-facing text. Bangla is the default; English is a full translation.
/// Use `S.of(context)` in widgets.
abstract class S {
  const S();

  static S of(BuildContext context) => forLang(Localizations.maybeLocaleOf(context)?.languageCode == 'en' ? Lang.en : Lang.bn);
  static S forLang(Lang lang) => lang == Lang.en ? const _En() : const _Bn();

  Lang get lang;
  String n(Object v) => Fmt.digits(v, lang);

  // App
  String get appName;
  String get tagline;
  String get gas;
  String get power;
  String utility(Utility u) => u == Utility.gas ? gas : power;

  /// Short state word for buttons and pills: On / Low / Off.
  String stateShort(Utility u, DisplayState s);

  /// Full sentence-like label: "No gas", "Power cut".
  String stateLong(Utility u, DisplayState s);

  String confirmedBy(int count);
  String unconfirmed(int reports);
  String get noRecentReports;
  String ago(DateTime t, DateTime now) => Fmt.ago(t, now, lang);
  String clock(DateTime t) => Fmt.clock(t, lang);
  String clockMinutes(int m) => Fmt.clockMinutes(m, lang);
  String dayMonth(DateTime t) => Fmt.dayMonth(t, lang);
  String dateTime(DateTime t) => Fmt.dateTime(t, lang);
  String weekday(DateTime t) => Fmt.weekday(t, lang);

  // Generic
  String get ok;
  String get cancel;
  String get retry;
  String get save;
  String get done;
  String get continueLabel;
  String get notNow;
  String get loading;
  String get errOffline;
  String get errGeneric;
  String get errVerify;
  String get errNotSignedIn;

  // Navigation
  String get tabHome;
  String get tabBoard;
  String get tabDiary;
  String get tabNotices;
  String get settings;

  // Onboarding
  String get chooseLanguage;
  String get pickHomeTitle;
  String get pickHomeBody;
  String get searchAreas;
  String get noAreaMatches;
  String get alertsTitle;
  String get alertsBody;
  String get alertsAllow;

  // Home
  String get yourAreas;
  String get homeBadge;
  String get reportNow;
  String reportQuestion(String area);
  String get reportGasQuestion;
  String get reportPowerQuestion;
  String get reportSent;
  String cooldown(int minutes);
  String get addArea;
  String get addAreaShort;
  String followLimit(int max);
  String get latestNotice;
  String get pullToRefresh;
  String get offlineBanner;

  // Board
  String get boardTitle;
  String get boardSubtitle;
  String get legend;

  // Area detail
  String get follow;
  String get following;
  String get unfollow;
  String get setAsHome;
  String get homeAreaSet;
  String get last24h;
  String get noHistory;
  String get hoursAgoAxis;
  String get now;
  String get noticesForArea;
  String get reportForThisArea;

  // Sponsor
  String get sponsored;
  String get advertiseTitle;
  String get advertiseBody;
  String get contactUs;

  // Diary
  String get diaryTitle;
  String usuallyBack(String time);
  String diaryRange(String earliest, String latest, int days);
  String diaryProgress(int have, int need);
  String get diaryEmptyTitle;
  String get diaryEmptyBody;
  String get last7Days;
  String get last30Days;
  String get unlock30;
  String unlockedUntil(String time);
  String get adNotReady;
  String get diaryPrivacy;
  String get diaryLegendNoData;

  // Notices
  String get noticesTitle;
  String get myAreas;
  String get allAreas;
  String get noNoticesTitle;
  String get noNoticesBody;
  String get viewSource;
  String get activeNow;
  String get upcoming;
  String get ended;
  String get notAffiliated;
  String source(NoticeSource s);

  // Settings
  String get language;
  String get homeArea;
  String get followedAreas;
  String get alerts;
  String get alertGasBack;
  String get alertGasGone;
  String get alertPowerCut;
  String get alertPowerBack;
  String get alertNotices;
  String get alertsAppliesTo;
  String get alertsBlocked;
  String get openSettings;
  String get privacyPolicy;
  String get about;
  String get aboutBody;
  String get sendFeedback;
  String get advertise;
  String get version;
  String get unlockSlot;
  String slotsUsed(int used, int max);
  String get theme;
  String get themeSystem;
  String get themeLight;
  String get themeDark;

  // Widget
  String get widgetSent;
  String get widgetWait;
  String get widgetFailed;
  String get widgetPickArea;
  String get widgetUpdated;
}

class _Bn extends S {
  const _Bn();
  @override
  Lang get lang => Lang.bn;

  @override
  String get appName => 'গ্যাস আছে?';
  @override
  String get tagline => 'আপনার এলাকায় এখন গ্যাস আর বিদ্যুৎ আছে কি না, প্রতিবেশীদের কাছ থেকে জানুন।';
  @override
  String get gas => 'গ্যাস';
  @override
  String get power => 'বিদ্যুৎ';

  @override
  String stateShort(Utility u, DisplayState s) => switch (s) {
        DisplayState.ache => 'আছে',
        DisplayState.low => 'কম',
        DisplayState.nai => 'নেই',
        DisplayState.unknown => 'জানা নেই',
      };

  @override
  String stateLong(Utility u, DisplayState s) => switch (s) {
        DisplayState.ache => '${utility(u)} আছে',
        DisplayState.low => 'গ্যাসের চাপ কম',
        DisplayState.nai => u == Utility.gas ? 'গ্যাস নেই' : 'লোডশেডিং চলছে',
        DisplayState.unknown => 'কোনো সাম্প্রতিক রিপোর্ট নেই',
      };

  @override
  String confirmedBy(int count) => '${n(count)} জন নিশ্চিত করেছেন';
  @override
  String unconfirmed(int reports) => '${n(reports)} জনের রিপোর্ট · এখনো নিশ্চিত নয়';
  @override
  String get noRecentReports => 'গত ২ ঘণ্টায় কোনো রিপোর্ট নেই';

  @override
  String get ok => 'ঠিক আছে';
  @override
  String get cancel => 'বাতিল';
  @override
  String get retry => 'আবার চেষ্টা করুন';
  @override
  String get save => 'সংরক্ষণ';
  @override
  String get done => 'হয়ে গেছে';
  @override
  String get continueLabel => 'চালিয়ে যান';
  @override
  String get notNow => 'এখন না';
  @override
  String get loading => 'লোড হচ্ছে…';
  @override
  String get errOffline => 'ইন্টারনেট সংযোগ নেই। সংযোগ দেখে আবার চেষ্টা করুন।';
  @override
  String get errGeneric => 'কিছু একটা সমস্যা হয়েছে। একটু পরে আবার চেষ্টা করুন।';
  @override
  String get errVerify => 'অ্যাপটি যাচাই করা যায়নি। Play Store বা App Store থেকে নামানো অ্যাপটি ব্যবহার করুন।';
  @override
  String get errNotSignedIn => 'সংযোগ তৈরি হচ্ছে, কয়েক সেকেন্ড পরে আবার চেষ্টা করুন।';

  @override
  String get tabHome => 'হোম';
  @override
  String get tabBoard => 'ঢাকা';
  @override
  String get tabDiary => 'ডায়েরি';
  @override
  String get tabNotices => 'নোটিশ';
  @override
  String get settings => 'সেটিংস';

  @override
  String get chooseLanguage => 'ভাষা বেছে নিন';
  @override
  String get pickHomeTitle => 'আপনার বাসা কোন এলাকায়?';
  @override
  String get pickHomeBody => 'এই এলাকার গ্যাস আর বিদ্যুতের খবর আপনি সবার আগে দেখবেন। পরে বদলানো যাবে।';
  @override
  String get searchAreas => 'এলাকার নাম লিখুন';
  @override
  String get noAreaMatches => 'এই নামে কোনো এলাকা পাওয়া যায়নি';
  @override
  String get alertsTitle => 'গ্যাস এলেই জানিয়ে দেব';
  @override
  String get alertsBody => 'আপনার এলাকায় অন্তত ৩ জন যখন নিশ্চিত করবেন যে গ্যাস এসেছে, তখনই একটি নোটিফিকেশন পাবেন। রাতে রান্নার জন্য আর জেগে বসে থাকতে হবে না।';
  @override
  String get alertsAllow => 'অ্যালার্ট চালু করুন';

  @override
  String get yourAreas => 'আপনার এলাকা';
  @override
  String get homeBadge => 'বাসা';
  @override
  String get reportNow => 'এখনকার অবস্থা জানান';
  @override
  String reportQuestion(String area) => '$area-এ এখন কী অবস্থা?';
  @override
  String get reportGasQuestion => 'গ্যাস';
  @override
  String get reportPowerQuestion => 'বিদ্যুৎ';
  @override
  String get reportSent => 'ধন্যবাদ! আপনার রিপোর্ট প্রতিবেশীদের কাজে লাগবে।';
  @override
  String cooldown(int minutes) => 'আবার রিপোর্ট করতে ${n(minutes)} মিনিট অপেক্ষা করুন';
  @override
  String get addArea => 'আরেকটি এলাকা অনুসরণ করুন';
  @override
  String get addAreaShort => 'এলাকা যোগ করুন';
  @override
  String followLimit(int max) => 'সর্বোচ্চ ${n(max)}টি এলাকা অনুসরণ করা যায়।';
  @override
  String get latestNotice => 'সাম্প্রতিক নোটিশ';
  @override
  String get pullToRefresh => 'রিফ্রেশ করতে নিচে টানুন';
  @override
  String get offlineBanner => 'অফলাইন · শেষ পাওয়া তথ্য দেখাচ্ছে';

  @override
  String get boardTitle => 'ঢাকা এখন';
  @override
  String get boardSubtitle => 'প্রতিটি এলাকার সর্বশেষ রিপোর্ট';
  @override
  String get legend => 'সংকেত';

  @override
  String get follow => 'অনুসরণ করুন';
  @override
  String get following => 'অনুসরণ করছেন';
  @override
  String get unfollow => 'অনুসরণ বাদ দিন';
  @override
  String get setAsHome => 'বাসার এলাকা করুন';
  @override
  String get homeAreaSet => 'বাসার এলাকা বদলানো হয়েছে';
  @override
  String get last24h => 'গত ২৪ ঘণ্টা';
  @override
  String get noHistory => 'গত ২৪ ঘণ্টায় এই এলাকা থেকে কোনো রিপোর্ট আসেনি।';
  @override
  String get hoursAgoAxis => '২৪ ঘণ্টা আগে';
  @override
  String get now => 'এখন';
  @override
  String get noticesForArea => 'এই এলাকার নোটিশ';
  @override
  String get reportForThisArea => 'এই এলাকার অবস্থা জানান';

  @override
  String get sponsored => 'স্পন্সর';
  @override
  String get advertiseTitle => 'এখানে আপনার ব্যবসার বিজ্ঞাপন';
  @override
  String get advertiseBody => 'গ্যাস না থাকলে এলাকার মানুষ এই কার্ডটি দেখেন। এলপিজি সিলিন্ডার, ইলেকট্রিক চুলা ও আইপিএস বিক্রেতাদের জন্য।';
  @override
  String get contactUs => 'যোগাযোগ করুন';

  @override
  String get diaryTitle => 'আমার গ্যাস ডায়েরি';
  @override
  String usuallyBack(String time) => 'সাধারণত গ্যাস আসে $time-এর দিকে';
  @override
  String diaryRange(String earliest, String latest, int days) => 'সবচেয়ে আগে $earliest, সবচেয়ে দেরিতে $latest · ${n(days)} দিনের হিসাব';
  @override
  String diaryProgress(int have, int need) => '${n(need)} দিনের মধ্যে ${n(have)} দিনের তথ্য জমেছে';
  @override
  String get diaryEmptyTitle => 'আপনার গ্যাসের ধরন এখানে দেখা যাবে';
  @override
  String get diaryEmptyBody => 'গ্যাস চলে গেলে "নেই" আর ফিরে এলে "আছে" চাপুন। ৫ দিনের মধ্যে অ্যাপটি বলে দেবে আপনার এলাকায় সাধারণত কখন গ্যাস আসে।';
  @override
  String get last7Days => 'গত ৭ দিন';
  @override
  String get last30Days => 'গত ৩০ দিন';
  @override
  String get unlock30 => 'একটি বিজ্ঞাপন দেখে ৩০ দিনের হিসাব খুলুন';
  @override
  String unlockedUntil(String time) => '৩০ দিনের হিসাব খোলা থাকবে $time পর্যন্ত';
  @override
  String get adNotReady => 'এই মুহূর্তে বিজ্ঞাপন পাওয়া যাচ্ছে না। একটু পরে আবার চেষ্টা করুন।';
  @override
  String get diaryPrivacy => 'ডায়েরি শুধু আপনার ফোনেই থাকে।';
  @override
  String get diaryLegendNoData => 'তথ্য নেই';

  @override
  String get noticesTitle => 'সরকারি নোটিশ';
  @override
  String get myAreas => 'আমার এলাকা';
  @override
  String get allAreas => 'সব এলাকা';
  @override
  String get noNoticesTitle => 'এখন কোনো নোটিশ নেই';
  @override
  String get noNoticesBody => 'তিতাস, ডেসকো বা ডিপিডিসি নতুন নোটিশ দিলে এখানে দেখাবে।';
  @override
  String get viewSource => 'মূল নোটিশ দেখুন';
  @override
  String get activeNow => 'চলছে';
  @override
  String get upcoming => 'আসছে';
  @override
  String get ended => 'শেষ';
  @override
  String get notAffiliated => '"গ্যাস আছে?" তিতাস, ডেসকো বা ডিপিডিসির সঙ্গে যুক্ত নয়। প্রতিটি নোটিশের মূল সূত্র দেওয়া আছে।';
  @override
  String source(NoticeSource s) => switch (s) {
        NoticeSource.titas => 'তিতাস গ্যাস',
        NoticeSource.desco => 'ডেসকো',
        NoticeSource.dpdc => 'ডিপিডিসি',
        NoticeSource.other => 'সরকারি নোটিশ',
      };

  @override
  String get language => 'ভাষা';
  @override
  String get homeArea => 'বাসার এলাকা';
  @override
  String get followedAreas => 'অনুসরণ করা এলাকা';
  @override
  String get alerts => 'অ্যালার্ট';
  @override
  String get alertGasBack => 'গ্যাস ফিরে এলে';
  @override
  String get alertGasGone => 'গ্যাস চলে গেলে';
  @override
  String get alertPowerCut => 'লোডশেডিং শুরু হলে';
  @override
  String get alertPowerBack => 'বিদ্যুৎ ফিরে এলে';
  @override
  String get alertNotices => 'নতুন সরকারি নোটিশ';
  @override
  String get alertsAppliesTo => 'আপনার অনুসরণ করা সব এলাকার জন্য প্রযোজ্য।';
  @override
  String get alertsBlocked => 'এই ফোনে নোটিফিকেশন বন্ধ আছে। অ্যালার্ট পেতে ফোনের সেটিংস থেকে চালু করুন।';
  @override
  String get openSettings => 'চালু করুন';
  @override
  String get privacyPolicy => 'গোপনীয়তা নীতি';
  @override
  String get about => 'অ্যাপ সম্পর্কে';
  @override
  String get aboutBody =>
      '"গ্যাস আছে?" প্রতিবেশীদের রিপোর্ট থেকে ঢাকার প্রতিটি এলাকার গ্যাস ও বিদ্যুতের অবস্থা দেখায়। এটি তিতাস, ডেসকো বা ডিপিডিসির সঙ্গে যুক্ত নয়। কোনো নাম, ফোন নম্বর বা লোকেশন নেওয়া হয় না।';
  @override
  String get sendFeedback => 'মতামত পাঠান';
  @override
  String get advertise => 'বিজ্ঞাপন দিন';
  @override
  String get version => 'সংস্করণ';
  @override
  String get unlockSlot => 'বিজ্ঞাপন দেখে আরেকটি এলাকা যোগ করুন';
  @override
  String slotsUsed(int used, int max) => '${n(max)}টির মধ্যে ${n(used)}টি এলাকা';
  @override
  String get theme => 'থিম';
  @override
  String get themeSystem => 'ফোনের মতো';
  @override
  String get themeLight => 'হালকা';
  @override
  String get themeDark => 'গাঢ়';

  @override
  String get widgetSent => 'রিপোর্ট পাঠানো হয়েছে';
  @override
  String get widgetWait => 'একটু পরে আবার চাপুন';
  @override
  String get widgetFailed => 'পাঠানো যায়নি';
  @override
  String get widgetPickArea => 'অ্যাপ খুলে এলাকা বেছে নিন';
  @override
  String get widgetUpdated => 'আপডেট';
}

class _En extends S {
  const _En();
  @override
  Lang get lang => Lang.en;

  @override
  String get appName => 'Gas Ache?';
  @override
  String get tagline => 'Know if your area has gas and power right now, straight from your neighbours.';
  @override
  String get gas => 'Gas';
  @override
  String get power => 'Power';

  @override
  String stateShort(Utility u, DisplayState s) => switch (s) {
        DisplayState.ache => 'On',
        DisplayState.low => 'Low',
        DisplayState.nai => 'Off',
        DisplayState.unknown => 'Unknown',
      };

  @override
  String stateLong(Utility u, DisplayState s) => switch (s) {
        DisplayState.ache => u == Utility.gas ? 'Gas is on' : 'Power is on',
        DisplayState.low => 'Low gas pressure',
        DisplayState.nai => u == Utility.gas ? 'No gas' : 'Power cut',
        DisplayState.unknown => 'No recent reports',
      };

  @override
  String confirmedBy(int count) => '$count people confirmed';
  @override
  String unconfirmed(int reports) => reports == 1 ? '1 report · not confirmed yet' : '$reports reports · not confirmed yet';
  @override
  String get noRecentReports => 'No reports in the last 2 hours';

  @override
  String get ok => 'OK';
  @override
  String get cancel => 'Cancel';
  @override
  String get retry => 'Try again';
  @override
  String get save => 'Save';
  @override
  String get done => 'Done';
  @override
  String get continueLabel => 'Continue';
  @override
  String get notNow => 'Not now';
  @override
  String get loading => 'Loading…';
  @override
  String get errOffline => 'No internet connection. Check it and try again.';
  @override
  String get errGeneric => 'Something went wrong. Please try again in a moment.';
  @override
  String get errVerify => "This app couldn't be verified. Please use the version from Google Play or the App Store.";
  @override
  String get errNotSignedIn => 'Still connecting. Try again in a few seconds.';

  @override
  String get tabHome => 'Home';
  @override
  String get tabBoard => 'Dhaka';
  @override
  String get tabDiary => 'Diary';
  @override
  String get tabNotices => 'Notices';
  @override
  String get settings => 'Settings';

  @override
  String get chooseLanguage => 'Choose language';
  @override
  String get pickHomeTitle => 'Which area do you live in?';
  @override
  String get pickHomeBody => "You'll see gas and power news for this area first. You can change it later.";
  @override
  String get searchAreas => 'Search areas';
  @override
  String get noAreaMatches => 'No area matches that name';
  @override
  String get alertsTitle => "We'll tell you the moment gas is back";
  @override
  String get alertsBody =>
      'When at least 3 neighbours confirm gas is back in your area, you get a notification. No more staying up late waiting to cook.';
  @override
  String get alertsAllow => 'Turn on alerts';

  @override
  String get yourAreas => 'Your areas';
  @override
  String get homeBadge => 'Home';
  @override
  String get reportNow => 'Report what you see';
  @override
  String reportQuestion(String area) => "What's it like in $area right now?";
  @override
  String get reportGasQuestion => 'Gas';
  @override
  String get reportPowerQuestion => 'Power';
  @override
  String get reportSent => 'Thanks! Your report helps your neighbours.';
  @override
  String cooldown(int minutes) => 'You can report again in $minutes min';
  @override
  String get addArea => 'Follow another area';
  @override
  String get addAreaShort => 'Add area';
  @override
  String followLimit(int max) => 'You can follow up to $max areas.';
  @override
  String get latestNotice => 'Latest notice';
  @override
  String get pullToRefresh => 'Pull down to refresh';
  @override
  String get offlineBanner => 'Offline · showing last known data';

  @override
  String get boardTitle => 'Dhaka now';
  @override
  String get boardSubtitle => 'Latest reports from every area';
  @override
  String get legend => 'Legend';

  @override
  String get follow => 'Follow';
  @override
  String get following => 'Following';
  @override
  String get unfollow => 'Unfollow';
  @override
  String get setAsHome => 'Make home area';
  @override
  String get homeAreaSet => 'Home area changed';
  @override
  String get last24h => 'Last 24 hours';
  @override
  String get noHistory => 'No reports from this area in the last 24 hours.';
  @override
  String get hoursAgoAxis => '24 h ago';
  @override
  String get now => 'Now';
  @override
  String get noticesForArea => 'Notices for this area';
  @override
  String get reportForThisArea => 'Report for this area';

  @override
  String get sponsored => 'Sponsored';
  @override
  String get advertiseTitle => 'Advertise your business here';
  @override
  String get advertiseBody => 'People in this area see this card when their gas is out. For LPG, electric stove and IPS sellers.';
  @override
  String get contactUs => 'Contact us';

  @override
  String get diaryTitle => 'My gas diary';
  @override
  String usuallyBack(String time) => 'Gas usually comes back around $time';
  @override
  String diaryRange(String earliest, String latest, int days) => 'Earliest $earliest, latest $latest · based on $days days';
  @override
  String diaryProgress(int have, int need) => '$have of $need days collected';
  @override
  String get diaryEmptyTitle => 'Your gas pattern will show up here';
  @override
  String get diaryEmptyBody =>
      'Tap "Off" when gas goes and "On" when it comes back. Within 5 days the app tells you when gas usually returns in your area.';
  @override
  String get last7Days => 'Last 7 days';
  @override
  String get last30Days => 'Last 30 days';
  @override
  String get unlock30 => 'Watch an ad to unlock 30 days';
  @override
  String unlockedUntil(String time) => '30-day view unlocked until $time';
  @override
  String get adNotReady => 'No ad is available right now. Please try again later.';
  @override
  String get diaryPrivacy => 'Your diary stays on this phone.';
  @override
  String get diaryLegendNoData => 'No data';

  @override
  String get noticesTitle => 'Official notices';
  @override
  String get myAreas => 'My areas';
  @override
  String get allAreas => 'All areas';
  @override
  String get noNoticesTitle => 'No notices right now';
  @override
  String get noNoticesBody => 'New notices from Titas, DESCO or DPDC will show up here.';
  @override
  String get viewSource => 'View original notice';
  @override
  String get activeNow => 'Now';
  @override
  String get upcoming => 'Upcoming';
  @override
  String get ended => 'Ended';
  @override
  String get notAffiliated => 'Gas Ache? is not affiliated with Titas, DESCO or DPDC. Every notice links to its original source.';
  @override
  String source(NoticeSource s) => switch (s) {
        NoticeSource.titas => 'Titas Gas',
        NoticeSource.desco => 'DESCO',
        NoticeSource.dpdc => 'DPDC',
        NoticeSource.other => 'Official notice',
      };

  @override
  String get language => 'Language';
  @override
  String get homeArea => 'Home area';
  @override
  String get followedAreas => 'Followed areas';
  @override
  String get alerts => 'Alerts';
  @override
  String get alertGasBack => 'Gas comes back';
  @override
  String get alertGasGone => 'Gas goes out';
  @override
  String get alertPowerCut => 'Load shedding starts';
  @override
  String get alertPowerBack => 'Power comes back';
  @override
  String get alertNotices => 'New official notice';
  @override
  String get alertsAppliesTo => 'Applies to every area you follow.';
  @override
  String get alertsBlocked => 'Notifications are turned off for this app. Turn them on in your phone settings to get alerts.';
  @override
  String get openSettings => 'Turn on';
  @override
  String get privacyPolicy => 'Privacy policy';
  @override
  String get about => 'About';
  @override
  String get aboutBody =>
      'Gas Ache? shows gas and power status for Dhaka neighbourhoods, based on reports from residents. It is not affiliated with Titas, DESCO or DPDC. No name, phone number or location is collected.';
  @override
  String get sendFeedback => 'Send feedback';
  @override
  String get advertise => 'Advertise with us';
  @override
  String get version => 'Version';
  @override
  String get unlockSlot => 'Watch an ad to follow one more area';
  @override
  String slotsUsed(int used, int max) => '$used of $max areas';
  @override
  String get theme => 'Theme';
  @override
  String get themeSystem => 'Match phone';
  @override
  String get themeLight => 'Light';
  @override
  String get themeDark => 'Dark';

  @override
  String get widgetSent => 'Report sent';
  @override
  String get widgetWait => 'Wait a bit, then try again';
  @override
  String get widgetFailed => "Couldn't send";
  @override
  String get widgetPickArea => 'Open the app to pick your area';
  @override
  String get widgetUpdated => 'Updated';
}
