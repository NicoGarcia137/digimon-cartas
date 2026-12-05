import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';

import '../app/decks.dart';
import '../app/library.dart';
import '../data/collection_store.dart';
import 'app.dart';
import 'card_page.dart';
import 'recommend_page.dart';
import 'tilt_card.dart';
import 'widgets.dart';

Future<void> _save(
  BuildContext context,
  Apply apply,
  CollectionData Function() change,
) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await apply(change());
  } on LibraryError catch (error) {
    messenger.showSnackBar(SnackBar(content: Text(error.message)));
  } on Exception {
    messenger.showSnackBar(const SnackBar(content: Text('Could not save.')));
  }
}

String? _coverUrl(CollectionData data, Deck deck) =>
    data.cards[deck.coverCardId ?? deck.cards.keys.firstOrNull]?.imageUrl;

String _summary(CollectionData data, Deck deck) =>
    '${mainCount(data, deck)}/$mainDeckSize cards\n'
    'Digi-Egg ${eggCount(data, deck)}/$eggDeckSize\n'
    'Side ${deck.side.values.fold(0, (sum, n) => sum + n)}';

class DecksPage extends StatelessWidget {
  const DecksPage({
    super.key,
    required this.data,
    required this.apply,
    required this.lookup,
    required this.current,
    required this.changes,
    required this.metaLists,
  });

  final MetaLists metaLists;

  final CollectionData data;
  final Apply apply;
  final CardLookup lookup;

  /// The latest data, for pages pushed on top of this one.
  final CollectionData Function() current;
  final Listenable changes;

  Future<void> _create(BuildContext context) async {
    var name = '';
    final result = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('New deck'),
        content: TextFormField(
          decoration: const InputDecoration(labelText: 'Deck name'),
          onChanged: (value) => name = value,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, name),
            child: const Text('Create'),
          ),
        ],
      ),
    );
    if (result == null || !context.mounted) return;
    await _save(context, apply, () => createDeck(current(), result));
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      FilledButton.icon(
        onPressed: () => _create(context),
        icon: const Icon(CupertinoIcons.add),
        label: const Text('New deck'),
      ),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) =>
                RecommendPage(data: data, lists: metaLists, lookup: lookup),
          ),
        ),
        icon: const Icon(CupertinoIcons.lightbulb),
        label: const Text('Suggest a deck'),
      ),
      const SizedBox(height: 12),
      if (data.decks.isEmpty)
        const Padding(
          padding: EdgeInsets.all(32),
          child: Text(
            'No decks yet. Create one and fill it with your cards.',
            textAlign: TextAlign.center,
          ),
        ),
      for (final deck in data.decks)
        CardRow(
          imageUrl: _coverUrl(data, deck),
          title: deck.name,
          details: _summary(data, deck),
          trailing: const Icon(CupertinoIcons.chevron_forward, size: 18),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => ListenableBuilder(
                listenable: changes,
                builder: (_, _) => DeckPage(
                  deckId: deck.id,
                  data: current(),
                  apply: apply,
                  lookup: lookup,
                ),
              ),
            ),
          ),
        ),
    ],
  );
}

/// One deck: its face card in 3D, its cards and where each one is kept.
class DeckPage extends StatelessWidget {
  const DeckPage({
    super.key,
    required this.deckId,
    required this.data,
    required this.apply,
    required this.lookup,
  });

  final String deckId;
  final CollectionData data;
  final Apply apply;
  final CardLookup lookup;

  Future<void> _addCard(BuildContext context, {bool side = false}) async {
    final owned = {for (final e in data.entries) e.cardId};
    final free = [
      for (final id in owned)
        if (freeCopies(data, id) > 0) id,
    ];
    final picked = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(side ? 'Add to side deck' : 'Add from your collection'),
        content: SizedBox(
          width: 320,
          height: 360,
          child: ListView(
            children: [
              if (free.isEmpty) const Text('No free cards.'),
              for (final id in free)
                ListTile(
                  leading: CardArt(data.cards[id]?.imageUrl, width: 40),
                  title: Text(data.cards[id]?.label ?? id),
                  subtitle: Text(
                    '${data.cards[id]?.card.code} - '
                    '${freeCopies(data, id)} free',
                  ),
                  onTap: () => Navigator.pop(dialog, id),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked == null || !context.mounted) return;
    final deck = data.decks.firstWhere((d) => d.id == deckId);
    await _save(
      context,
      apply,
      () => setDeckCount(
        data,
        deckId,
        picked,
        ((side ? deck.side : deck.cards)[picked] ?? 0) + 1,
        side: side,
      ),
    );
  }

  String _places(String cardId) => data.entries
      .where((e) => e.cardId == cardId)
      .map((e) => describePlace(data, e.containerId, e.slot))
      .join('; ');

  Widget _row(
    BuildContext context,
    String id,
    int count, {
    bool side = false,
  }) => CardRow(
    imageUrl: data.cards[id]?.imageUrl,
    title: '$count x ${data.cards[id]?.label ?? id}',
    highlight: _places(id),
    details: data.cards[id]?.card.code ?? '',
    onTap: () => openCard(
      context,
      code: data.cards[id]!.card.code,
      versionId: id,
      lookup: lookup,
      data: data,
    ),
    trailing: PopupMenuButton<String>(
      onSelected: (action) => _save(
        context,
        apply,
        () => switch (action) {
          'cover' => setCover(data, deckId, id),
          'more' => setDeckCount(data, deckId, id, count + 1, side: side),
          _ => setDeckCount(data, deckId, id, count - 1, side: side),
        },
      ),
      itemBuilder: (_) => [
        if (!side)
          const PopupMenuItem(value: 'cover', child: Text('Use as cover')),
        const PopupMenuItem(value: 'more', child: Text('Add a copy')),
        const PopupMenuItem(value: 'less', child: Text('Take one out')),
      ],
    ),
  );

  Widget _heading(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 4),
    child: Text(text, style: Theme.of(context).textTheme.titleLarge),
  );

  @override
  Widget build(BuildContext context) {
    final deck = data.decks.where((d) => d.id == deckId).firstOrNull;
    if (deck == null) return const Scaffold();
    return Scaffold(
      appBar: AppBar(
        title: Text(deck.name),
        actions: [
          IconButton(
            tooltip: 'Delete deck',
            icon: const Icon(CupertinoIcons.delete),
            onPressed: () async {
              final navigator = Navigator.of(context);
              final sure = await showDialog<bool>(
                context: context,
                builder: (dialog) => AlertDialog(
                  title: Text('Delete ${deck.name}?'),
                  content: const Text('Your cards stay in the collection.'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialog),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(dialog, true),
                      child: const Text('Delete'),
                    ),
                  ],
                ),
              );
              if (sure != true || !context.mounted) return;
              navigator.pop();
              await _save(context, apply, () => deleteDeck(data, deckId));
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(child: TiltCard(_coverUrl(data, deck))),
          const SizedBox(height: 16),
          Text(_summary(data, deck), textAlign: TextAlign.center),
          for (final warning in copyWarnings(data, deck))
            Text(
              warning,
              textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: () => _addCard(context),
            icon: const Icon(CupertinoIcons.add),
            label: const Text('Add card'),
          ),
          for (final egg in [false, true])
            if (deck.cards.keys.any((id) => isEgg(data, id) == egg)) ...[
              _heading(context, egg ? 'Digi-Egg deck' : 'Main deck'),
              for (final MapEntry(key: id, value: count) in deck.cards.entries)
                if (isEgg(data, id) == egg) _row(context, id, count),
            ],
          _heading(context, 'Side deck'),
          for (final MapEntry(key: id, value: count) in deck.side.entries)
            _row(context, id, count, side: true),
          OutlinedButton(
            onPressed: () => _addCard(context, side: true),
            child: const Text('Add to side deck'),
          ),
        ],
      ),
    );
  }
}
