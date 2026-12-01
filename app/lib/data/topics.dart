import 'models.dart';

/// FCM topic names. Must match firebase/functions/src/messages.ts topicName().
String topicName(Lang lang, AlertKind kind, String areaId) => '${lang.name}_${kind.topicEvent}_$areaId';

final _validTopic = RegExp(r'^[a-zA-Z0-9\-_.~%]{1,900}$');

/// Every topic this person should be subscribed to.
Set<String> desiredTopics({
  required Lang lang,
  required Iterable<String> followedAreaIds,
  required Set<AlertKind> enabled,
}) {
  final out = <String>{};
  for (final area in followedAreaIds) {
    for (final kind in enabled) {
      final t = topicName(lang, kind, area);
      if (_validTopic.hasMatch(t)) out.add(t);
    }
  }
  return out;
}

class TopicDiff {
  const TopicDiff(this.subscribe, this.unsubscribe);
  final Set<String> subscribe;
  final Set<String> unsubscribe;
  bool get isEmpty => subscribe.isEmpty && unsubscribe.isEmpty;
}

TopicDiff diffTopics(Set<String> current, Set<String> desired) =>
    TopicDiff(desired.difference(current), current.difference(desired));
