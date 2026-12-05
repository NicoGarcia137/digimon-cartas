import 'dart:convert';
import 'dart:io';

import '../domain/container.dart';
import '../domain/routing.dart';
import '../domain/sale.dart';

/// Copies of one card version held in one container.
class Entry {
  const Entry({
    required this.cardId,
    required this.containerId,
    required this.count,
    required this.group,
    this.slot,
  });

  final String cardId;
  final String containerId;
  final int count;
  final String group;

  /// Folder slot; null in boxes.
  final int? slot;
}

/// Everything the user owns and has configured.
class CollectionData {
  const CollectionData({
    this.containers = const [],
    this.rules = const [],
    this.overrides = const {},
    this.saleDecisions = const {},
    this.entries = const [],
  });

  final List<StorageContainer> containers;
  final List<RoutingRule> rules;

  /// Manual destinations, keyed by card code.
  final Map<String, String> overrides;

  /// Keyed by card version id.
  final Map<String, SaleDecision> saleDecisions;

  final List<Entry> entries;
}

/// Keeps the collection in one JSON file on the phone.
class CollectionStore {
  CollectionStore(this.file);

  final File file;

  /// Throws [FormatException] on damaged content, so it is never overwritten
  /// with an empty collection by mistake.
  Future<CollectionData> load() async {
    if (!await file.exists()) return const CollectionData();
    final text = await file.readAsString();
    try {
      return _decode(jsonDecode(text) as Map<String, dynamic>);
    } on TypeError catch (error) {
      throw FormatException('Unexpected collection data: $error');
    } on ArgumentError catch (error) {
      throw FormatException('Unexpected collection data: $error');
    }
  }

  /// Writes a temporary file first, so an interrupted save keeps the old one.
  Future<void> save(CollectionData data) async {
    final temporary = File('${file.path}.tmp');
    await temporary.writeAsString(jsonEncode(_encode(data)), flush: true);
    await temporary.rename(file.path);
  }

  Map<String, dynamic> _encode(CollectionData data) => {
    'version': 1,
    'containers': [
      for (final c in data.containers)
        {
          'id': c.id,
          'name': c.name,
          'capacity': c.capacity,
          'pocketsPerPage': c.pocketsPerPage,
        },
    ],
    'rules': [
      for (final r in data.rules)
        {'field': r.field.name, 'value': r.value, 'containerId': r.containerId},
    ],
    'overrides': data.overrides,
    'saleDecisions': {
      for (final MapEntry(:key, :value) in data.saleDecisions.entries)
        key: {'sell': value.sell, 'note': value.note},
    },
    'entries': [
      for (final e in data.entries)
        {
          'cardId': e.cardId,
          'containerId': e.containerId,
          'slot': e.slot,
          'count': e.count,
          'group': e.group,
        },
    ],
  };

  CollectionData _decode(Map<String, dynamic> json) => CollectionData(
    containers: [
      for (final c in json['containers'] as List)
        c['pocketsPerPage'] == null
            ? StorageContainer.box(
                id: c['id'] as String,
                name: c['name'] as String,
                capacity: c['capacity'] as int,
              )
            : StorageContainer.folder(
                id: c['id'] as String,
                name: c['name'] as String,
                capacity: c['capacity'] as int,
                pocketsPerPage: c['pocketsPerPage'] as int,
              ),
    ],
    rules: [
      for (final r in json['rules'] as List)
        RoutingRule(
          field: RuleField.values.byName(r['field'] as String),
          value: r['value'] as String,
          containerId: r['containerId'] as String,
        ),
    ],
    overrides: Map<String, String>.from(json['overrides'] as Map),
    saleDecisions: {
      for (final MapEntry(:key, :value)
          in (json['saleDecisions'] as Map<String, dynamic>).entries)
        key: value['sell'] as bool
            ? SaleDecision.sell(value['note'] as String)
            : SaleDecision.keep(value['note'] as String),
    },
    entries: [
      for (final e in json['entries'] as List)
        Entry(
          cardId: e['cardId'] as String,
          containerId: e['containerId'] as String,
          slot: e['slot'] as int?,
          count: e['count'] as int,
          group: e['group'] as String,
        ),
    ],
  );
}
