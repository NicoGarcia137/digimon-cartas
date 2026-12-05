import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoSlidingSegmentedControl;
import 'package:material_ui/material_ui.dart';

import '../app/recommend.dart';
import '../data/collection_store.dart';
import 'card_page.dart';

typedef MetaLists = Future<List<MetaList>> Function();

/// Tournament decks ranked by how much of each you already own.
class RecommendPage extends StatefulWidget {
  const RecommendPage({
    super.key,
    required this.data,
    required this.lists,
    required this.lookup,
  });

  final CollectionData data;
  final MetaLists lists;
  final CardLookup lookup;

  @override
  State<RecommendPage> createState() => _RecommendPageState();
}

class _RecommendPageState extends State<RecommendPage> {
  late Future<List<MetaList>> _lists = widget.lists();
  var _meta = true;

  Map<String, int> _owned() {
    final owned = <String, int>{};
    for (final entry in widget.data.entries) {
      final code = widget.data.cards[entry.cardId]?.card.code;
      if (code != null) owned[code] = (owned[code] ?? 0) + entry.count;
    }
    return owned;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Suggested')),
    body: FutureBuilder(
      future: _lists,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: FilledButton(
              onPressed: () => setState(() => _lists = widget.lists()),
              child: const Text('Could not load decks. Retry'),
            ),
          );
        }
        final lists = snapshot.data;
        if (lists == null) {
          return const Center(child: CircularProgressIndicator.adaptive());
        }
        final shown = [
          for (final r in recommend(lists, _owned()))
            if (r.meta == _meta) r,
        ];
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            CupertinoSlidingSegmentedControl<bool>(
              groupValue: _meta,
              children: const {true: Text('Meta'), false: Text('Off-meta')},
              onValueChanged: (value) => setState(() => _meta = value!),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'From ${lists.length} community tournament lists of the last '
                '60 days (Limitless).',
                textAlign: TextAlign.center,
              ),
            ),
            if (shown.isEmpty)
              const Text('No decks here.', textAlign: TextAlign.center),
            for (final r in shown) _tile(context, r),
          ],
        );
      },
    ),
  );

  Widget _tile(BuildContext context, Recommendation r) => Card(
    child: ExpansionTile(
      title: Text(r.archetype),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'You have ${r.have} of ${r.total} - '
            'played in ${(r.share * 100).toStringAsFixed(0)}% of lists',
          ),
          const SizedBox(height: 6),
          LinearProgressIndicator(
            value: r.total == 0 ? 0 : r.have / r.total,
            semanticsLabel: '${r.archetype} cards owned',
          ),
        ],
      ),
      children: [
        ListTile(
          dense: true,
          title: Text('List from ${r.list.event}'),
          subtitle: Text(
            r.missing.isEmpty ? 'You have every card.' : 'Missing:',
          ),
        ),
        for (final MapEntry(:key, :value) in r.missing.entries)
          ListTile(
            dense: true,
            title: Text('$value x ${r.list.names[key] ?? key}'),
            subtitle: Text(key),
            onTap: () => openCard(
              context,
              code: key,
              lookup: widget.lookup,
              data: widget.data,
            ),
          ),
      ],
    ),
  );
}
