import 'package:material_ui/material_ui.dart';

import '../app/library.dart';
import '../data/collection_store.dart';
import '../domain/container.dart';
import 'card_page.dart';

/// Card picture in the printed card's proportions.
class CardArt extends StatelessWidget {
  const CardArt(this.url, {super.key, this.width = 72});

  final String? url;
  final double width;

  @override
  Widget build(BuildContext context) {
    final fallback = ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      child: const Icon(Icons.style),
    );
    final address = url;
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        width: width,
        height: width / 0.716,
        child: address == null
            ? fallback
            : Image.network(
                address,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => fallback,
              ),
      ),
    );
  }
}

/// A tappable row with a card picture, a title and details.
class CardRow extends StatelessWidget {
  const CardRow({
    super.key,
    required this.imageUrl,
    required this.title,
    required this.details,
    this.highlight,
    this.onTap,
    this.trailing,
  });

  final String? imageUrl;
  final String title;
  final String details;

  /// Shown in the accent color, such as where the card is.
  final String? highlight;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final note = highlight;
    return Card(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CardArt(imageUrl),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (note != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          note,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    const SizedBox(height: 6),
                    Text(
                      details,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
        ),
      ),
    );
  }
}

/// Lists what a folder or box holds, in pocket order.
void showContents(
  BuildContext context,
  CollectionData data,
  StorageContainer container,
  CardLookup lookup,
) {
  final held = data.entries.where((e) => e.containerId == container.id).toList()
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
                leading: CardArt(data.cards[e.cardId]?.imageUrl, width: 40),
                title: Text(
                  '${e.count} x ${data.cards[e.cardId]?.label ?? e.cardId}',
                ),
                subtitle: Text(describePlace(data, container.id, e.slot)),
                onTap: () {
                  final code = data.cards[e.cardId]?.card.code;
                  if (code == null) return;
                  openCard(
                    context,
                    code: code,
                    versionId: e.cardId,
                    lookup: lookup,
                    data: data,
                  );
                },
              ),
          ],
        ),
      ),
    ),
  );
}
