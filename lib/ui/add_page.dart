import 'package:material_ui/material_ui.dart';

import '../app/library.dart';
import '../data/card_catalog.dart';
import '../data/collection_store.dart';
import '../domain/sale.dart';
import 'app.dart';

class AddPage extends StatefulWidget {
  const AddPage({
    super.key,
    required this.data,
    required this.apply,
    required this.findVersions,
    required this.arsPerUsd,
  });

  final CollectionData data;
  final Apply apply;
  final FindVersions findVersions;
  final double? arsPerUsd;

  @override
  State<AddPage> createState() => _AddPageState();
}

class _AddPageState extends State<AddPage> {
  final _code = TextEditingController();
  List<CardVersion> _versions = const [];
  var _busy = false;
  String? _message;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    if (_busy || _code.text.trim().isEmpty) return;
    setState(() {
      _busy = true;
      _message = null;
      _versions = const [];
    });
    try {
      final found = await widget.findVersions(_code.text);
      setState(() {
        _versions = found;
        if (found.isEmpty) _message = 'No card found for that code.';
      });
    } on Exception {
      setState(() => _message = 'Could not reach the card catalog.');
    } finally {
      setState(() => _busy = false);
    }
  }

  Future<void> _add(CardVersion version) async {
    final choice = await showDialog<_Choice>(
      context: context,
      builder: (_) => _AddDialog(data: widget.data, version: version),
    );
    if (choice == null) return;
    String message;
    try {
      final added = addCopy(
        widget.data,
        version,
        destination: choice.destination,
        decision: choice.sell ? SaleDecision.sell(choice.note) : null,
      );
      await widget.apply(added.data);
      final place = describePlace(added.data, added.containerId, added.slot);
      message = 'Put it in: $place';
      if (added.advice.reason == SaleReason.excess) {
        message += '\nExtra copy (more than 7): for sale.';
      } else if (added.advice.reason == SaleReason.price) {
        message += '\nWorth selling: it reached your price limit.';
      }
    } on LibraryError catch (error) {
      message = error.message;
    } on Exception {
      message = 'Could not save. Nothing was added.';
    }
    if (mounted) setState(() => _message = message);
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      TextField(
        controller: _code,
        textCapitalization: TextCapitalization.characters,
        decoration: InputDecoration(
          labelText: 'Card code (for example BT10-008)',
          suffixIcon: IconButton(
            tooltip: 'Search',
            icon: const Icon(Icons.search),
            onPressed: _search,
          ),
        ),
        onSubmitted: (_) => _search(),
      ),
      if (_busy) const LinearProgressIndicator(),
      if (_message != null)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              _message!,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
        ),
      for (final version in _versions)
        ListTile(
          leading: version.imageUrl == null
              ? const Icon(Icons.image_not_supported)
              : Image.network(
                  version.imageUrl!,
                  width: 48,
                  errorBuilder: (_, _, _) =>
                      const Icon(Icons.image_not_supported),
                ),
          title: Text(version.label),
          subtitle: Text(
            'Market ${priceText(version.prices.firstOrNull?.market, widget.arsPerUsd)}\n'
            'Median ${priceText(version.prices.firstOrNull?.median, widget.arsPerUsd)}',
          ),
          onTap: () => _add(version),
        ),
    ],
  );
}

class _Choice {
  const _Choice({this.destination, this.sell = false, this.note = ''});

  final String? destination;
  final bool sell;
  final String note;
}

class _AddDialog extends StatefulWidget {
  const _AddDialog({required this.data, required this.version});

  final CollectionData data;
  final CardVersion version;

  @override
  State<_AddDialog> createState() => _AddDialogState();
}

class _AddDialogState extends State<_AddDialog> {
  String? _destination;
  var _sell = false;
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.version.label),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButtonFormField<String?>(
            initialValue: _destination,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Destination'),
            items: [
              const DropdownMenuItem(child: Text('Follow my rules')),
              for (final c in widget.data.containers)
                DropdownMenuItem(value: c.id, child: Text(c.name)),
            ],
            onChanged: (value) => _destination = value,
          ),
          SwitchListTile(
            title: const Text('Send to sale folder'),
            value: _sell,
            onChanged: (value) => setState(() => _sell = value),
          ),
          if (_sell)
            TextField(
              controller: _note,
              decoration: const InputDecoration(labelText: 'Reason'),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(
          context,
          _Choice(destination: _destination, sell: _sell, note: _note.text),
        ),
        child: const Text('Add'),
      ),
    ],
  );
}
