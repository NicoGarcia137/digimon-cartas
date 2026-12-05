import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoIcons, CupertinoSlidingSegmentedControl;
import 'package:material_ui/material_ui.dart';

import '../app/library.dart';
import '../data/card_catalog.dart';
import '../data/collection_store.dart';
import '../domain/card_code.dart';
import '../domain/container.dart';
import '../domain/sale.dart';
import 'advanced_search.dart';
import 'app.dart';
import 'card_page.dart';
import 'setup_page.dart';
import 'widgets.dart';

class AddPage extends StatefulWidget {
  const AddPage({
    super.key,
    required this.data,
    required this.apply,
    required this.findVersions,
    required this.searchCards,
    required this.scanText,
    required this.lookup,
    required this.sets,
    required this.setCards,
    required this.filterCards,
    required this.arsPerUsd,
  });

  final CollectionData data;
  final Apply apply;
  final FindVersions findVersions;
  final SearchCards searchCards;
  final ScanText scanText;
  final CardLookup lookup;
  final Future<List<CardSet>> Function(Game game) sets;
  final SetCards setCards;
  final FilterCards filterCards;
  final double? arsPerUsd;

  @override
  State<AddPage> createState() => _AddPageState();
}

class _AddPageState extends State<AddPage> {
  final _code = TextEditingController();
  List<CardVersion> _versions = const [];
  List<CardMatch> _matches = const [];
  List<String> _codes = const [];

  /// Null searches by card code.
  SearchBy? _by;

  /// Browsing by expansion: the typed text filters the list of sets.
  var _bySet = false;
  List<CardSet> _sets = const [];
  List<CardMatch> _designs = const [];
  var _busy = false;
  String? _message;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _loadSets() => _load(() async {
    final sets = await widget.sets(Game.digimon);
    setState(() => _sets = sets);
  });

  Future<void> _openSet(CardSet set) => _load(() async {
    final designs = await widget.setCards(set.id);
    setState(() {
      _designs = designs;
      if (designs.isEmpty) _message = 'This expansion has no cards.';
    });
  });

  Future<void> _advanced() async {
    final fields = await Navigator.push<Map<String, String>>(
      context,
      MaterialPageRoute(builder: (_) => const AdvancedSearch()),
    );
    if (fields == null || !mounted) return;
    await _load(() async {
      final matches = await widget.filterCards(fields);
      setState(() {
        _matches = matches;
        _message = matches.isEmpty
            ? 'No card matches those fields.'
            : '${matches.length} cards found.';
      });
    });
  }

  Future<void> _search() async {
    if (_bySet) {
      await _loadSets();
      return;
    }
    final text = _code.text.trim();
    if (_busy || text.isEmpty) return;
    final by = _by;
    await _load(() async {
      if (by == null) {
        await _showVersions(text);
        return;
      }
      final matches = await widget.searchCards(by, text);
      setState(() {
        _matches = matches;
        if (matches.isEmpty) _message = 'No card found.';
      });
    });
  }

  Future<void> _scan() async {
    if (_busy) return;
    final String? text;
    try {
      text = await widget.scanText(context);
    } on Exception {
      setState(() => _message = 'Could not use the camera.');
      return;
    }
    if (text == null || !mounted) return;
    final codes = findCardCodes(text);
    if (codes.length == 1) {
      _code.text = codes.single;
      await _load(() => _showVersions(codes.single));
      return;
    }
    setState(() {
      _codes = codes;
      _versions = const [];
      _matches = const [];
      _message = codes.isEmpty
          ? 'No code found. Try closer, or type it.'
          : 'Several codes found. Choose one.';
    });
  }

  Widget _sheetButton(String code) => IconButton(
    tooltip: 'Card details $code',
    icon: const Icon(CupertinoIcons.info_circle),
    onPressed: () =>
        openCard(context, code: code, lookup: widget.lookup, data: widget.data),
  );

  Future<void> _showVersions(String code) async {
    final found = await widget.findVersions(code);
    setState(() {
      _versions = found;
      if (found.isEmpty) _message = 'No card found for that code.';
    });
  }

  Future<void> _load(Future<void> Function() task) async {
    setState(() {
      _busy = true;
      _message = null;
      _versions = const [];
      _matches = const [];
      _codes = const [];
      _sets = const [];
      _designs = const [];
    });
    try {
      await task();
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
      final created = choice.created;
      final added = addCopy(
        created == null
            ? widget.data
            : widget.data.copyWith(
                containers: [...widget.data.containers, created],
              ),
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
      FilledButton.icon(
        onPressed: _busy ? null : _scan,
        icon: const Icon(CupertinoIcons.camera_fill),
        label: const Text('Scan card'),
      ),
      const SizedBox(height: 12),
      // The control needs non-null values; null means "by code".
      CupertinoSlidingSegmentedControl<String>(
        groupValue: _bySet ? 'set' : _by?.name ?? 'code',
        children: const {
          'code': Text('Code'),
          'name': Text('Name'),
          'trait': Text('Archetype'),
          'set': Text('Set'),
        },
        onValueChanged: (value) {
          setState(() {
            _by = SearchBy.values.asNameMap()[value];
            _bySet = value == 'set';
            _code.clear();
            _versions = const [];
            _matches = const [];
            _codes = const [];
            _sets = const [];
            _designs = const [];
            _message = null;
          });
          if (value == 'set') _loadSets();
        },
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _code,
        decoration: InputDecoration(
          labelText: _bySet
              ? 'Filter expansions'
              : switch (_by) {
                  null => 'Card code, like BT10-087',
                  SearchBy.name => 'Card name',
                  SearchBy.trait => 'Archetype (for example Xros Heart)',
                },
          suffixIcon: IconButton(
            tooltip: 'Search',
            icon: const Icon(CupertinoIcons.search),
            onPressed: _search,
          ),
        ),
        onChanged: (_) {
          if (_bySet) setState(() {});
        },
        onSubmitted: (_) {
          if (!_bySet) _search();
        },
      ),
      TextButton.icon(
        onPressed: _busy ? null : _advanced,
        icon: const Icon(CupertinoIcons.slider_horizontal_3),
        label: const Text('Advanced search'),
      ),
      if (_busy) const LinearProgressIndicator(),
      if (_message != null)
        Card(
          color: Theme.of(context).colorScheme.secondaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              _message!,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
        ),
      for (final code in _codes)
        ListTile(
          title: Text(code),
          onTap: _busy ? null : () => _load(() => _showVersions(code)),
        ),
      for (final set in _sets)
        if (set.name.toLowerCase().contains(_code.text.trim().toLowerCase()))
          Card(
            child: ListTile(
              title: Text(set.name),
              trailing: const Icon(CupertinoIcons.chevron_forward, size: 18),
              onTap: _busy ? null : () => _openSet(set),
            ),
          ),
      if (_designs.isNotEmpty)
        Wrap(
          spacing: 8,
          runSpacing: 12,
          children: [
            for (final design in _designs)
              InkWell(
                onTap: _busy
                    ? null
                    : () => _load(() => _showVersions(design.code)),
                child: SizedBox(
                  width: 100,
                  child: Column(
                    children: [
                      CardArt(design.imageUrl, width: 100),
                      Text(design.code),
                      _sheetButton(design.code),
                    ],
                  ),
                ),
              ),
          ],
        ),
      for (final match in _matches)
        ListTile(
          title: Text(match.name),
          subtitle: Text('${match.code} - ${match.type}'),
          trailing: _sheetButton(match.code),
          onTap: _busy ? null : () => _load(() => _showVersions(match.code)),
        ),
      for (final version in _versions)
        CardRow(
          imageUrl: version.imageUrl,
          title: version.label,
          highlight: version.setName.isEmpty ? null : version.setName,
          details:
              'Market ${priceText(version.prices.firstOrNull?.market, widget.arsPerUsd)}\n'
              'Median ${priceText(version.prices.firstOrNull?.median, widget.arsPerUsd)}',
          onTap: () => _add(version),
          trailing: IconButton(
            tooltip: 'Card details',
            icon: const Icon(CupertinoIcons.info_circle),
            onPressed: () => openCard(
              context,
              code: version.card.code,
              versionId: version.id,
              lookup: widget.lookup,
              data: widget.data,
            ),
          ),
        ),
    ],
  );
}

class _Choice {
  const _Choice({
    this.destination,
    this.created,
    this.sell = false,
    this.note = '',
  });

  /// A folder or box made while adding.
  final StorageContainer? created;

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
  StorageContainer? _created;
  var _sell = false;
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _newContainer() async {
    final created = await showDialog<StorageContainer>(
      context: context,
      builder: (_) => const ContainerDialog(),
    );
    if (created == null) return;
    setState(() {
      _created = created;
      _destination = created.id;
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.version.label),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButtonFormField<String?>(
            key: ValueKey(_created?.id),
            initialValue: _destination,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Destination'),
            items: [
              const DropdownMenuItem(child: Text('Follow my rules')),
              // The new one is already in the data while the dialog closes.
              for (final c in [
                ...widget.data.containers.where((c) => c.id != _created?.id),
                ?_created,
              ])
                DropdownMenuItem(value: c.id, child: Text(c.name)),
            ],
            onChanged: (value) => _destination = value,
          ),
          TextButton(
            onPressed: _newContainer,
            child: const Text('New folder or box'),
          ),
          SwitchListTile.adaptive(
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
          _Choice(
            destination: _destination,
            // An unused new folder is not kept.
            created: _destination == _created?.id ? _created : null,
            sell: _sell,
            note: _note.text,
          ),
        ),
        child: const Text('Add'),
      ),
    ],
  );
}
