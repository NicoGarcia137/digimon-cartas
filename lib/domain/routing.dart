/// The card data that routing rules can look at.
class CardInfo {
  const CardInfo({
    required this.code,
    required this.name,
    this.traits = const [],
  });

  final String code;
  final String name;
  final List<String> traits;
}

enum RuleField { name, trait, code }

/// Sends matching cards to one container. Matching ignores case.
class RoutingRule {
  const RoutingRule({
    required this.field,
    required this.value,
    required this.containerId,
  });

  final RuleField field;
  final String value;
  final String containerId;

  bool matches(CardInfo card) {
    final wanted = value.trim().toLowerCase();
    if (wanted.isEmpty) return false;
    return switch (field) {
      RuleField.name => card.name.toLowerCase().contains(wanted),
      RuleField.trait => card.traits.any((t) => t.toLowerCase() == wanted),
      RuleField.code => card.code.toLowerCase() == wanted,
    };
  }
}

/// Decides which container a card belongs to.
class CardRouter {
  const CardRouter({
    required this.rules,
    required this.fallbackContainerId,
    this.overrides = const {},
  });

  /// Checked in order; the first match wins.
  final List<RoutingRule> rules;

  /// Manual corrections, keyed by card code.
  final Map<String, String> overrides;

  final String fallbackContainerId;

  String route(CardInfo card) {
    final manual = overrides[card.code];
    if (manual != null) return manual;
    for (final rule in rules) {
      if (rule.matches(card)) return rule.containerId;
    }
    return fallbackContainerId;
  }
}
