import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';

import '../app/library.dart';
import '../app/wishlist.dart';
import '../data/cardtrader.dart';
import '../data/collection_store.dart';
import 'app.dart';
import 'widgets.dart';

/// Everything the wishlist needs from outside the app.
class Shop {
  const Shop({
    required this.price,
    required this.readToken,
    required this.saveToken,
    required this.arsRates,
    required this.share,
  });

  final Future<ShopPrice?> Function(int blueprintId, String token) price;
  final Future<String> Function() readToken;
  final Future<void> Function(String token) saveToken;

  /// Pesos per unit of each currency.
  final Future<Map<String, double>> Function() arsRates;

  /// Hands a spreadsheet to another app.
  final Future<void> Function(String csv) share;
}

class WishlistPage extends StatefulWidget {
  const WishlistPage({
    super.key,
    required this.data,
    required this.apply,
    required this.shop,
  });

  final CollectionData data;
  final Apply apply;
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
    } on LibraryError catch (error) {
      if (mounted) _say(error.message);
    } on Exception {
      if (mounted) _say(failure);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<String?> _ask(String title, String label, {bool secret = false}) {
    var text = '';
    return showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(title),
        content: TextFormField(
          obscureText: secret,
          autocorrect: false,
          enableSuggestions: false,
          decoration: InputDecoration(labelText: label),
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
  }

  Future<void> _setToken() async {
    final token = await _ask(
      'CardTrader token',
      'From your CardTrader settings',
      secret: true,
    );
    if (token == null) return;
    await _run(
      () => widget.shop.saveToken(token.trim()),
      'Could not save the token.',
    );
  }

  Future<void> _link(Wish wish) async {
    final link = await _ask('CardTrader link', 'Paste the card page address');
    if (link == null || !mounted) return;
    await _run(
      () => widget.apply(linkWish(widget.data, wish.cardId, link)),
      'Could not save.',
    );
  }

  Future<void> _quantity(Wish wish, int quantity) => _run(
    () => widget.apply(setWishQuantity(widget.data, wish.cardId, quantity)),
    'Could not save.',
  );

  Future<void> _updatePrices() => _run(() async {
    final token = await widget.shop.readToken();
    if (token.isEmpty) {
      throw const LibraryError('Add your CardTrader token first.');
    }
    final found = <String, ShopPrice?>{};
    for (final wish in widget.data.wishlist) {
      final id = wish.blueprintId;
      if (id != null) found[wish.cardId] = await widget.shop.price(id, token);
    }
    if (found.isEmpty) {
      throw const LibraryError('Add a CardTrader link to a card first.');
    }
    // Read widget.data again: it may have changed while downloading.
    var data = widget.data;
    for (final MapEntry(:key, :value) in found.entries) {
      data = priceWish(data, key, value?.cents, value?.currency);
    }
    await widget.apply(data);
  }, 'Could not read CardTrader. Check the token.');

  Future<void> _export() => _run(() async {
    Map<String, double> rates;
    try {
      rates = await widget.shop.arsRates();
    } on Exception {
      rates = const {};
    }
    await widget.shop.share(wishlistCsv(widget.data, rates));
  }, 'Could not export.');

  String _price(Wish w) {
    if (w.blueprintId == null) return 'Tap to add its CardTrader link';
    final cents = w.priceCents;
    if (cents == null) return 'No Near Mint price yet';
    return 'NM ${(cents / 100).toStringAsFixed(2)} ${w.currency} each';
  }

  @override
  Widget build(BuildContext context) {
    final wishes = widget.data.wishlist;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        FilledButton.icon(
          onPressed: _busy || wishes.isEmpty ? null : _updatePrices,
          icon: const Icon(CupertinoIcons.refresh),
          label: const Text('Update prices'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _busy || wishes.isEmpty ? null : _export,
          icon: const Icon(CupertinoIcons.share),
          label: const Text('Export to Excel'),
        ),
        TextButton(
          onPressed: _busy ? null : _setToken,
          child: const Text('CardTrader token'),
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
            highlight: _price(w),
            details: w.code,
            onTap: () => _link(w),
            trailing: Column(
              children: [
                IconButton(
                  tooltip: 'One more ${w.code}',
                  icon: const Icon(CupertinoIcons.plus_circle),
                  onPressed: () => _quantity(w, w.quantity + 1),
                ),
                IconButton(
                  tooltip: 'One less ${w.code}',
                  icon: const Icon(CupertinoIcons.minus_circle),
                  onPressed: () => _quantity(w, w.quantity - 1),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
