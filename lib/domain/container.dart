/// A page and a pocket inside a folder, both counted from 1.
class Location {
  const Location({required this.page, required this.pocket});

  final int page;
  final int pocket;

  @override
  bool operator ==(Object other) =>
      other is Location && other.page == page && other.pocket == pocket;

  @override
  int get hashCode => Object.hash(page, pocket);

  @override
  String toString() => 'page $page, pocket $pocket';
}

/// A folder or a box that holds cards in numbered slots starting at 0.
class StorageContainer {
  const StorageContainer.folder({
    required this.id,
    required this.name,
    required this.capacity,
    required int this.pocketsPerPage,
  });

  const StorageContainer.box({
    required this.id,
    required this.name,
    this.capacity = 400,
  }) : pocketsPerPage = null;

  final String id;
  final String name;
  final int capacity;

  /// Null for boxes, which have no pages.
  final int? pocketsPerPage;

  int? get pageCount {
    final pockets = pocketsPerPage;
    return pockets == null ? null : (capacity / pockets).ceil();
  }

  /// Returns where [slot] sits, or null when the container has no pages.
  Location? locate(int slot) {
    RangeError.checkValidIndex(slot, this, 'slot', capacity);
    final pockets = pocketsPerPage;
    if (pockets == null) return null;
    return Location(page: slot ~/ pockets + 1, pocket: slot % pockets + 1);
  }
}
