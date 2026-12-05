import 'package:material_ui/material_ui.dart';

import '../data/collection_store.dart';
import '../domain/container.dart';
import '../domain/routing.dart';
import '../app/library.dart';
import 'app.dart';
import 'cover_dialog.dart';

class SetupPage extends StatelessWidget {
  const SetupPage({
    super.key,
    required this.data,
    required this.apply,
    required this.coverSource,
  });

  final CoverSource coverSource;

  final CollectionData data;
  final Apply apply;

  Future<void> _save(BuildContext context, CollectionData next) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await apply(next);
    } on Exception {
      messenger.showSnackBar(const SnackBar(content: Text('Could not save.')));
    }
  }

  Future<void> _addContainer(BuildContext context) async {
    final created = await showDialog<StorageContainer>(
      context: context,
      builder: (_) => const ContainerDialog(),
    );
    if (created == null || !context.mounted) return;
    await _save(
      context,
      data.copyWith(containers: [...data.containers, created]),
    );
  }

  Future<void> _pickCover(BuildContext context, StorageContainer target) async {
    final url = await showDialog<String>(
      context: context,
      builder: (_) => CoverDialog(source: coverSource),
    );
    if (url == null || !context.mounted) return;
    await _save(
      context,
      data.copyWith(
        containers: [
          for (final c in data.containers)
            if (c.id == target.id) c.withCover(url) else c,
        ],
      ),
    );
  }

  void _showContents(BuildContext context, StorageContainer container) {
    final held =
        data.entries.where((e) => e.containerId == container.id).toList()
          ..sort((a, b) => (a.slot ?? 0).compareTo(b.slot ?? 0));
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(container.name),
        content: SizedBox(
          width: 320,
          height: 360,
          child: ListView(
            children: [
              if (held.isEmpty) const Text('Empty.'),
              for (final e in held)
                ListTile(
                  title: Text(
                    '${e.count} x ${data.cards[e.cardId]?.label ?? e.cardId}',
                  ),
                  subtitle: Text(describePlace(data, container.id, e.slot)),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _addRule(BuildContext context) async {
    final rule = await showDialog<RoutingRule>(
      context: context,
      builder: (_) => _RuleDialog(containers: data.containers),
    );
    if (rule == null || !context.mounted) return;
    await _save(context, data.copyWith(rules: [...data.rules, rule]));
  }

  Widget _picker(
    BuildContext context,
    String label,
    String? value,
    CollectionData Function(String) change,
  ) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: DropdownButtonFormField<String>(
      key: ValueKey('$label $value'),
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: [
        for (final c in data.containers)
          DropdownMenuItem(value: c.id, child: Text(c.name)),
      ],
      onChanged: (id) {
        if (id != null) _save(context, change(id));
      },
    ),
  );

  /// Share of used pockets in a folder, or of card places in a box.
  double _fill(StorageContainer c) {
    final held = data.entries.where((e) => e.containerId == c.id);
    final used = c.pocketsPerPage == null
        ? held.fold(0, (sum, e) => sum + e.count)
        : held.length;
    return used / c.capacity;
  }

  String _containerName(String id) =>
      data.containers.where((c) => c.id == id).firstOrNull?.name ?? '?';

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      Text('Folders and boxes', style: Theme.of(context).textTheme.titleLarge),
      for (final c in data.containers)
        Card(
          child: ListTile(
            contentPadding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
            leading: CoverImage(c.coverUrl),
            onTap: () => _showContents(context, c),
            trailing: IconButton(
              tooltip: 'Box picture',
              icon: const Icon(Icons.image),
              onPressed: () => _pickCover(context, c),
            ),
            title: Text(
              c.name,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  c.pocketsPerPage == null
                      ? 'Box, ${c.capacity} cards'
                      : 'Folder, ${c.capacity} cards, ${c.pocketsPerPage} per page',
                ),
                const SizedBox(height: 6),
                LinearProgressIndicator(
                  value: _fill(c),
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(3),
                  semanticsLabel: '${c.name} used space',
                ),
              ],
            ),
          ),
        ),
      OutlinedButton(
        onPressed: () => _addContainer(context),
        child: const Text('Add folder or box'),
      ),
      const SizedBox(height: 16),
      _picker(
        context,
        'Cards without a rule go to',
        data.fallbackContainerId,
        (id) => data.copyWith(fallbackContainerId: id),
      ),
      _picker(
        context,
        'Sale folder',
        data.saleContainerId,
        (id) => data.copyWith(saleContainerId: id),
      ),
      TextFormField(
        initialValue: data.saleThresholdUsd?.toString(),
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: const InputDecoration(
          labelText: 'Suggest selling from US\$',
          helperText: 'Empty: never. Press done to save.',
        ),
        onFieldSubmitted: (text) {
          final value = double.tryParse(text.trim().replaceAll(',', '.'));
          if (value == null && text.trim().isNotEmpty) return;
          _save(context, data.copyWith(saleThresholdUsd: () => value));
        },
      ),
      const SizedBox(height: 24),
      Text('Rules', style: Theme.of(context).textTheme.titleLarge),
      const Text('The first rule that matches wins.'),
      for (final rule in data.rules)
        ListTile(
          title: Text('${rule.field.name}: ${rule.value}'),
          subtitle: Text(_containerName(rule.containerId)),
          trailing: IconButton(
            tooltip: 'Delete rule',
            icon: const Icon(Icons.delete),
            onPressed: () => _save(
              context,
              data.copyWith(
                rules: [
                  for (final r in data.rules)
                    if (!identical(r, rule)) r,
                ],
              ),
            ),
          ),
        ),
      OutlinedButton(
        onPressed: data.containers.isEmpty ? null : () => _addRule(context),
        child: const Text('Add rule'),
      ),
    ],
  );
}

/// Asks for a new folder or box and returns it.
class ContainerDialog extends StatefulWidget {
  const ContainerDialog({super.key});

  @override
  State<ContainerDialog> createState() => _ContainerDialogState();
}

class _ContainerDialogState extends State<ContainerDialog> {
  static const _kinds = {
    'folder12': 'Folder 480 (3x4)',
    'folder9': 'Folder 360 (3x3)',
    'box': 'Box 400',
  };

  final _name = TextEditingController();
  var _kind = 'folder12';

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    final id = '${DateTime.now().microsecondsSinceEpoch}';
    Navigator.pop(context, switch (_kind) {
      'folder12' => StorageContainer.folder(
        id: id,
        name: name,
        capacity: 480,
        pocketsPerPage: 12,
      ),
      'folder9' => StorageContainer.folder(
        id: id,
        name: name,
        capacity: 360,
        pocketsPerPage: 9,
      ),
      _ => StorageContainer.box(id: id, name: name),
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('New folder or box'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: _name,
          decoration: const InputDecoration(labelText: 'Name'),
        ),
        DropdownButtonFormField<String>(
          initialValue: _kind,
          decoration: const InputDecoration(labelText: 'Type'),
          items: [
            for (final MapEntry(:key, :value) in _kinds.entries)
              DropdownMenuItem(value: key, child: Text(value)),
          ],
          onChanged: (value) => _kind = value!,
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: _submit, child: const Text('Save')),
    ],
  );
}

class _RuleDialog extends StatefulWidget {
  const _RuleDialog({required this.containers});

  final List<StorageContainer> containers;

  @override
  State<_RuleDialog> createState() => _RuleDialogState();
}

class _RuleDialogState extends State<_RuleDialog> {
  final _value = TextEditingController();
  var _field = RuleField.name;
  late var _containerId = widget.containers.first.id;

  @override
  void dispose() {
    _value.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('New rule'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        DropdownButtonFormField<RuleField>(
          initialValue: _field,
          decoration: const InputDecoration(labelText: 'Match by'),
          items: [
            for (final f in RuleField.values)
              DropdownMenuItem(value: f, child: Text(f.name)),
          ],
          onChanged: (value) => _field = value!,
        ),
        TextField(
          controller: _value,
          decoration: const InputDecoration(
            labelText: 'Value (for example Xros Heart)',
          ),
        ),
        DropdownButtonFormField<String>(
          initialValue: _containerId,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Goes to'),
          items: [
            for (final c in widget.containers)
              DropdownMenuItem(value: c.id, child: Text(c.name)),
          ],
          onChanged: (value) => _containerId = value!,
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          if (_value.text.trim().isEmpty) return;
          Navigator.pop(
            context,
            RoutingRule(
              field: _field,
              value: _value.text.trim(),
              containerId: _containerId,
            ),
          );
        },
        child: const Text('Save'),
      ),
    ],
  );
}
