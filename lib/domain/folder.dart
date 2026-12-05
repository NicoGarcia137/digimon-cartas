import 'container.dart';

/// Copies of one card kept together in one folder pocket.
class Pocket {
  const Pocket({
    required this.cardId,
    required this.group,
    required this.count,
  });

  final String cardId;

  /// Archetype or use that owns the page, such as a routing rule value.
  final String group;
  final int count;
}

sealed class AddResult {
  const AddResult();
}

class Stored extends AddResult {
  const Stored(this.slot);

  final int slot;
}

/// The card already has a full pocket: the copy belongs in the sale pile.
class Excess extends AddResult {
  const Excess();
}

/// No free pocket on the group's pages and no empty page left.
class NoRoom extends AddResult {
  const NoRoom();
}

/// Places cards in a folder, keeping each group on its own pages.
class Folder {
  Folder(this.spec, {this.splitFullPockets = false})
    : assert(spec.pocketsPerPage != null);

  static const maxCopiesPerPocket = 7;

  final StorageContainer spec;

  /// Starts another pocket instead of reporting [Excess], as a sale folder does.
  final bool splitFullPockets;

  /// Occupied pockets, keyed by slot.
  final Map<int, Pocket> pockets = {};

  /// Adds one copy of [cardId], which identifies a specific card version.
  AddResult add(String cardId, {required String group}) {
    for (final MapEntry(key: slot, value: pocket) in pockets.entries) {
      if (pocket.cardId != cardId) continue;
      if (pocket.count >= maxCopiesPerPocket) {
        if (splitFullPockets) continue;
        return const Excess();
      }
      pockets[slot] = Pocket(
        cardId: cardId,
        group: pocket.group,
        count: pocket.count + 1,
      );
      return Stored(slot);
    }
    final slot = _freeSlot(group);
    if (slot == null) return const NoRoom();
    pockets[slot] = Pocket(cardId: cardId, group: group, count: 1);
    return Stored(slot);
  }

  int? _freeSlot(String group) {
    final size = spec.pocketsPerPage!;
    int? emptyPageStart;
    for (var start = 0; start < spec.capacity; start += size) {
      final end = (start + size).clamp(0, spec.capacity);
      final slots = [for (var s = start; s < end; s++) s];
      final owners = {for (final s in slots) ?pockets[s]?.group};
      if (owners.contains(group)) {
        for (final s in slots) {
          if (!pockets.containsKey(s)) return s;
        }
      } else if (owners.isEmpty) {
        emptyPageStart ??= start;
      }
    }
    return emptyPageStart;
  }
}
