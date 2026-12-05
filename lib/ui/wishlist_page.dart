import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';

import '../app/wishlist.dart';
import '../data/collection_store.dart';
import 'widgets.dart';

/// What the wishlist needs from outside the app.
class Shop {
  const Shop({required this.share});

  /// Hands a spreadsheet to another app.
  final Future<void> Function(String csv) share;
}

class WishlistPage extends StatefulWidget {
  const WishlistPage({
    super.key,
    required this.data,
    required this.change,
    required this.shop,
  });

  final CollectionData data;

  /// Saves a change made on the latest data.
  final Future<void> Function(CollectionData Function(CollectionData)) change;
  final Shop shop;

  @override
  State<WishlistPage> createState() => _WishlistPageState();
}

class _WishlistPageState extends State<WishlistPage> {
  var _busy = false;

  void _say(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _run(Future<void> Function() task, String failure) async {
    setState(() => _busy = true);
    try {
      await task();
    } on Exception {
      if (mounted) _say(failure);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Adds [step] to the quantity the card has when its turn comes.
  Future<void> _quantity(Wish wish, int step) async {
    try {
      await widget.change((data) {
        final now = data.wishlist
            .where((w) => w.cardId == wish.cardId)
            .firstOrNull;
        return now == null
            ? data
            : setWishQuantity(data, wish.cardId, now.quantity + step);
      });
    } on Exception {
      if (mounted) _say('Could not save.');
    }
  }

  Future<void> _export() => _run(
    () => widget.shop.share(wishlistCsv(widget.data)),
    'Could not export.',
  );

  @override
  Widget build(BuildContext context) {
    final wishes = widget.data.wishlist;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        OutlinedButton.icon(
          onPressed: _busy || wishes.isEmpty ? null : _export,
          icon: const Icon(CupertinoIcons.share),
          label: const Text('Export to Excel'),
        ),
        if (_busy) const LinearProgressIndicator(),
        if (wishes.isEmpty)
          const Padding(
            padding: EdgeInsets.all(32),
            child: Text(
              'Nothing wanted yet. Open a card and add it to the wishlist.',
              textAlign: TextAlign.center,
            ),
          ),
        for (final w in wishes)
          CardRow(
            imageUrl: w.imageUrl,
            title: '${w.quantity} x ${w.label}',
            details: w.code,
            trailing: Column(
              children: [
                IconButton(
                  tooltip: 'One more ${w.code}',
                  icon: const Icon(CupertinoIcons.plus_circle),
                  onPressed: () => _quantity(w, 1),
                ),
                IconButton(
                  tooltip: 'One less ${w.code}',
                  icon: const Icon(CupertinoIcons.minus_circle),
                  onPressed: () => _quantity(w, -1),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
