import 'package:cupertino_ui/cupertino_ui.dart'
    show
        CupertinoIcons,
        CupertinoSearchTextField,
        CupertinoSlidingSegmentedControl;
import 'package:material_ui/material_ui.dart';

import '../app/decks.dart';
import '../app/library.dart';
import '../data/collection_store.dart';
import 'app.dart';
import 'card_page.dart';
import 'cover_dialog.dart';
import 'widgets.dart';

class CollectionPage extends StatefulWidget {
  const CollectionPage({
    super.key,
    required this.data,
    required this.apply,
    required this.findVersions,
    required this.arsPerUsd,
    required this.lookup,
  });

  final CollectionData data;
  final Apply apply;
  final FindVersions findVersions;
  final double? arsPerUsd;
  final CardLookup lookup;

  @override
  State<CollectionPage> createState() => _CollectionPageState();
}

class _CollectionPageState extends State<CollectionPage> {
  var _query = '';
  var _byContainer = false;
  var _refreshing = false;

  Future<void> _run(CollectionData Function() change) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await widget.apply(change());
    } on LibraryError catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    } on Exception {
      messenger.showSnackBar(const SnackBar(content: Text('Could not save.')));
    }
  }

  Future<void> _editTags(String cardId) async {
    var text = widget.data.tags[cardId]?.join(', ') ?? '';
    final result = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Tags'),
        content: TextFormField(
          initialValue: text,
          decoration: const InputDecoration(
            labelText: 'Separate tags with commas',
          ),
          onChanged: (value) => text = value,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (result == null || !mounted) return;
    await _run(() => setTags(widget.data, cardId, result));
  }

  String _tagLine(List<String>? tags) =>
      tags == null ? '' : '\nTags: ${tags.join(', ')}';

  String _deckLine(List<String> decks) =>
      decks.isEmpty ? '' : '\nDecks: ${decks.join(', ')}';

  Future<void> _refreshPrices() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _refreshing = true);
    try {
      final codes = {for (final c in widget.data.cards.values) c.card.code};
      final versions = [
        for (final code in codes) ...await widget.findVersions(code),
      ];
      // Read widget.data again: it may have changed while downloading.
      await widget.apply(updatePrices(widget.data, versions));
    } on Exception {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not update prices.')),
      );
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final wanted = _query.trim().toLowerCase();
    final shown = [
      for (final entry in data.entries)
        if (data.cards[entry.cardId] case final stored?
            when '${stored.card.code} ${stored.label} ${stored.setName} '
                    '${data.tags[entry.cardId]?.join(' ') ?? ''}'
                .toLowerCase()
                .contains(wanted))
          (entry, stored),
    ];
    final total = data.entries.fold(
      0.0,
      (sum, e) => sum + (data.cards[e.cardId]?.marketUsd ?? 0) * e.count,
    );
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        CupertinoSlidingSegmentedControl<bool>(
          groupValue: _byContainer,
          children: const {false: Text('Cards'), true: Text('Containers')},
          onValueChanged: (value) => setState(() => _byContainer = value!),
        ),
        const SizedBox(height: 12),
        CupertinoSearchTextField(
          placeholder: _byContainer
              ? 'Folder or box name'
              : 'Name, code, expansion or tag',
          style: Theme.of(context).textTheme.bodyLarge,
          onChanged: (value) => setState(() => _query = value),
        ),
        const SizedBox(height: 8),
        if (_byContainer) ..._containers(data, wanted),
        if (!_byContainer) ...[
          ListTile(
            title: Text(
              'Total market ${priceText(total, widget.arsPerUsd)}',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            trailing: IconButton(
              tooltip: 'Update prices',
              icon: const Icon(CupertinoIcons.refresh),
              onPressed: _refreshing || data.cards.isEmpty
                  ? null
                  : _refreshPrices,
            ),
          ),
          if (_refreshing) const LinearProgressIndicator(),
          if (shown.isEmpty)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Text(
                data.entries.isEmpty
                    ? 'No cards yet. Scan one from the Add tab.'
                    : 'No card matches your search.',
                textAlign: TextAlign.center,
              ),
            ),
          for (final (entry, stored) in shown)
            CardRow(
              onTap: () => openCard(
                context,
                code: stored.card.code,
                versionId: entry.cardId,
                lookup: widget.lookup,
                data: widget.data,
              ),
              imageUrl: stored.imageUrl,
              title: '${entry.count} x ${stored.label}',
              highlight: describePlace(data, entry.containerId, entry.slot),
              details:
                  '${stored.card.code}\n'
                  'Market ${priceText(stored.marketUsd, widget.arsPerUsd)}\n'
                  'Median ${priceText(stored.medianUsd, widget.arsPerUsd)}'
                  '${_tagLine(data.tags[entry.cardId])}'
                  '${_deckLine(decksUsing(data, entry.cardId))}',
              trailing: PopupMenuButton<String>(
                onSelected: (action) => action == 'tags'
                    ? _editTags(entry.cardId)
                    : _run(
                        () => action == 'sell'
                            ? moveToSale(widget.data, entry.cardId, '')
                            : removeCopy(widget.data, entry),
                      ),
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'tags', child: Text('Edit tags')),
                  if (entry.containerId != data.saleContainerId)
                    const PopupMenuItem(
                      value: 'sell',
                      child: Text('Move all copies to sale'),
                    ),
                  const PopupMenuItem(
                    value: 'remove',
                    child: Text('Remove one copy'),
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }

  List<Widget> _containers(CollectionData data, String wanted) {
    final shown = [
      for (final c in data.containers)
        if (c.name.toLowerCase().contains(wanted)) c,
    ];
    return [
      if (shown.isEmpty)
        Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            data.containers.isEmpty
                ? 'No folders or boxes yet. Create one in Setup.'
                : 'No folder or box matches.',
            textAlign: TextAlign.center,
          ),
        ),
      for (final c in shown)
        Card(
          child: ListTile(
            leading: CoverImage(c.coverUrl),
            title: Text(c.name),
            subtitle: Text(
              '${data.entries.where((e) => e.containerId == c.id).fold(0, (sum, e) => sum + e.count)} cards',
            ),
            trailing: const Icon(CupertinoIcons.chevron_forward, size: 18),
            onTap: () => showContents(context, data, c, widget.lookup),
          ),
        ),
    ];
  }
}
