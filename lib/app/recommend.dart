/// A tournament deck list.
class MetaList {
  const MetaList({
    required this.archetype,
    required this.event,
    required this.cards,
    required this.names,
  });

  final String archetype;
  final String event;

  /// Copies per card code.
  final Map<String, int> cards;
  final Map<String, String> names;
}

/// How close the collection is to one archetype.
class Recommendation {
  const Recommendation({
    required this.list,
    required this.share,
    required this.meta,
    required this.have,
    required this.missing,
  });

  /// The tournament list of this archetype that the user is closest to.
  final MetaList list;

  /// Part of all sampled lists that play the archetype.
  final double share;
  final bool meta;
  final int have;

  /// Copies still needed, per card code.
  final Map<String, int> missing;

  String get archetype => list.archetype;
  int get total => list.cards.values.fold(0, (sum, n) => sum + n);
}

const metaShare = 0.05;

/// One entry per archetype, the ones you own most of first.
///
/// [owned] counts copies per card code, including those already in decks.
List<Recommendation> recommend(List<MetaList> lists, Map<String, int> owned) {
  final byArchetype = <String, List<MetaList>>{};
  for (final list in lists) {
    (byArchetype[list.archetype] ??= []).add(list);
  }

  Recommendation measure(MetaList list, double share) {
    var have = 0;
    final missing = <String, int>{};
    for (final MapEntry(:key, :value) in list.cards.entries) {
      final mine = (owned[key] ?? 0).clamp(0, value);
      have += mine;
      if (mine < value) missing[key] = value - mine;
    }
    return Recommendation(
      list: list,
      share: share,
      // "Other" mixes unrelated decks, so it never counts as meta.
      meta: list.archetype != 'Other' && share >= metaShare,
      have: have,
      missing: missing,
    );
  }

  double part(Recommendation r) => r.total == 0 ? 0 : r.have / r.total;

  return [
    for (final group in byArchetype.values)
      group
          .map((list) => measure(list, group.length / lists.length))
          .reduce((a, b) => part(b) > part(a) ? b : a),
  ]..sort((a, b) => part(b).compareTo(part(a)));
}
