import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';

import '../app/library.dart';
import '../data/card_catalog.dart';
import '../data/collection_store.dart';
import '../domain/ban_list.dart';
import 'app.dart';
import 'widgets.dart';

/// What the detail sheet needs to look a card up.
class CardLookup {
  const CardLookup({
    required this.versions,
    required this.details,
    this.arsPerUsd,
    this.wish,
  });

  /// Puts a version on the wishlist.
  final Future<void> Function(Wish wish)? wish;

  final FindVersions versions;
  final Future<CardDetails?> Function(String code) details;
  final double? arsPerUsd;
}

/// A player-card style sheet: art, stats, effects and every available art.
class CardPage extends StatefulWidget {
  const CardPage({
    super.key,
    required this.code,
    required this.lookup,
    required this.data,
    this.versionId,
  });

  final String code;
  final CardLookup lookup;
  final CollectionData data;

  /// The art shown first.
  final String? versionId;

  @override
  State<CardPage> createState() => _CardPageState();
}

class _CardPageState extends State<CardPage> {
  List<CardVersion> _versions = const [];
  CardDetails? _details;
  var _selected = 0;
  var _loading = true;
  var _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final versions = await widget.lookup.versions(widget.code);
      if (!mounted) return;
      final at = versions.indexWhere((v) => v.id == widget.versionId);
      setState(() {
        _versions = versions;
        _selected = at < 0 ? 0 : at;
      });
      final details = await widget.lookup.details(widget.code);
      if (mounted) setState(() => _details = details);
    } on Exception {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final version = _versions.isEmpty ? null : _versions[_selected];
    final details = _details;
    final price = version?.prices.firstOrNull;
    final owned = widget.data.entries.where(
      (e) => widget.data.cards[e.cardId]?.card.code == widget.code,
    );
    return Scaffold(
      appBar: AppBar(title: Text(widget.code)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_loading) const LinearProgressIndicator(),
          if (_failed) const Text('Could not load this card.'),
          Center(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: theme.colorScheme.primary.withValues(alpha: 0.35),
                    blurRadius: 32,
                    offset: const Offset(0, 12),
                  ),
                ],
              ),
              child: CardArt(version?.imageUrl, width: 240),
            ),
          ),
          if (_versions.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final (i, v) in _versions.indexed)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Semantics(
                          button: true,
                          selected: i == _selected,
                          label: v.label,
                          child: GestureDetector(
                            onTap: () => setState(() => _selected = i),
                            child: Opacity(
                              opacity: i == _selected ? 1 : 0.45,
                              child: CardArt(v.imageUrl, width: 56),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 16),
          Text(
            details?.name ?? version?.card.name ?? '',
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          if (banStatus(widget.code) case final status?)
            Text(
              '$status (list of $banListDate)',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: theme.colorScheme.error,
                fontWeight: FontWeight.w700,
              ),
            ),
          if (version != null)
            Text(
              '${version.label}\n${version.setName}\n'
              'Market ${priceText(price?.market, widget.lookup.arsPerUsd)}\n'
              'Median ${priceText(price?.median, widget.lookup.arsPerUsd)}',
              textAlign: TextAlign.center,
            ),
          if (details != null) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                for (final MapEntry(:key, :value) in details.stats.entries)
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          value,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(key, style: theme.textTheme.bodySmall),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final text in [
                  details.type,
                  details.color,
                  details.rarity,
                  ...details.traits,
                ])
                  if (text.isNotEmpty) Chip(label: Text(text)),
              ],
            ),
            for (final MapEntry(:key, :value) in details.effects.entries)
              Card(
                child: ListTile(title: Text(key), subtitle: Text(value)),
              ),
          ],
          if (widget.lookup.wish case final add? when version != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: FilledButton.icon(
                onPressed: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  var message = 'Added to your wishlist.';
                  try {
                    await add(
                      Wish(
                        cardId: version.id,
                        code: widget.code,
                        label: version.label,
                        imageUrl: version.imageUrl,
                      ),
                    );
                  } on Exception {
                    message = 'Could not save.';
                  }
                  messenger.showSnackBar(SnackBar(content: Text(message)));
                },
                icon: const Icon(CupertinoIcons.heart),
                label: const Text('Add to wishlist'),
              ),
            ),
          const SizedBox(height: 16),
          Text('In your collection', style: theme.textTheme.titleLarge),
          if (owned.isEmpty) const Text('You do not have this card yet.'),
          for (final e in owned)
            Card(
              child: ListTile(
                title: Text(
                  '${e.count} x ${widget.data.cards[e.cardId]!.label}',
                ),
                subtitle: Text(
                  describePlace(widget.data, e.containerId, e.slot),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

void openCard(
  BuildContext context, {
  required String code,
  required CardLookup lookup,
  required CollectionData data,
  String? versionId,
}) => Navigator.push(
  context,
  MaterialPageRoute<void>(
    builder: (_) =>
        CardPage(code: code, lookup: lookup, data: data, versionId: versionId),
  ),
);
