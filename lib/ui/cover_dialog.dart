import 'package:material_ui/material_ui.dart';

import '../data/card_catalog.dart';

/// Where the box pictures come from.
class CoverSource {
  const CoverSource({required this.sets, required this.covers});

  final Future<List<CardSet>> Function(Game game) sets;
  final Future<List<Cover>> Function(Game game, int setId) covers;
}

/// A small picture of a container, or an icon when it has none.
class CoverImage extends StatelessWidget {
  const CoverImage(this.url, {super.key});

  final String? url;

  @override
  Widget build(BuildContext context) {
    final address = url;
    const fallback = Icon(Icons.inventory_2);
    return SizedBox(
      width: 48,
      height: 48,
      child: address == null
          ? fallback
          : Image.network(address, errorBuilder: (_, _, _) => fallback),
    );
  }
}

/// Picks a game, then a set, then a box picture; returns its address.
class CoverDialog extends StatefulWidget {
  const CoverDialog({super.key, required this.source});

  final CoverSource source;

  @override
  State<CoverDialog> createState() => _CoverDialogState();
}

class _CoverDialogState extends State<CoverDialog> {
  Game? _game;
  List<CardSet>? _sets;
  List<Cover>? _covers;
  var _busy = false;
  String? _error;

  Future<void> _load(Future<void> Function() task) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await task();
    } on Exception {
      _error = 'Could not load the pictures.';
    }
    if (mounted) setState(() => _busy = false);
  }

  List<Widget> _items() {
    final game = _game;
    final sets = _sets;
    final covers = _covers;
    if (covers != null) {
      return [
        if (covers.isEmpty) const Text('This set has no box pictures.'),
        for (final cover in covers)
          ListTile(
            leading: CoverImage(cover.imageUrl),
            title: Text(cover.name),
            onTap: () => Navigator.pop(context, cover.imageUrl),
          ),
      ];
    }
    if (game != null && sets != null) {
      return [
        for (final set in sets)
          ListTile(
            title: Text(set.name),
            onTap: () => _load(() async {
              _covers = await widget.source.covers(game, set.id);
            }),
          ),
      ];
    }
    return [
      for (final option in Game.values)
        ListTile(
          title: Text(option.label),
          onTap: () => _load(() async {
            _sets = await widget.source.sets(option);
            _game = option;
          }),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final items = _items();
    return AlertDialog(
      title: const Text('Box picture'),
      content: SizedBox(
        width: 320,
        height: 360,
        child: _busy
            ? const Center(child: CircularProgressIndicator())
            : ListView(children: [if (_error != null) Text(_error!), ...items]),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}
