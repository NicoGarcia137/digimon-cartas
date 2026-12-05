enum SaleReason { excess, price, user }

/// The user's own choice for a card version, which beats any recommendation.
class SaleDecision {
  const SaleDecision.sell([this.note = '']) : sell = true;
  const SaleDecision.keep([this.note = '']) : sell = false;

  final bool sell;

  /// Why, in the user's words, such as "not interested".
  final String note;
}

class SaleAdvice {
  const SaleAdvice({required this.sell, this.reason});

  final bool sell;
  final SaleReason? reason;

  @override
  bool operator ==(Object other) =>
      other is SaleAdvice && other.sell == sell && other.reason == reason;

  @override
  int get hashCode => Object.hash(sell, reason);

  @override
  String toString() => 'sell: $sell, reason: ${reason?.name}';
}

/// Says whether a card should go to the sale folder.
class SaleAdvisor {
  const SaleAdvisor({this.priceThresholdUsd});

  /// Null means price never triggers a recommendation.
  final double? priceThresholdUsd;

  SaleAdvice advise({
    bool isExcess = false,
    double? marketPriceUsd,
    SaleDecision? decision,
  }) {
    if (decision != null) {
      return SaleAdvice(sell: decision.sell, reason: SaleReason.user);
    }
    if (isExcess) {
      return const SaleAdvice(sell: true, reason: SaleReason.excess);
    }
    final threshold = priceThresholdUsd;
    if (threshold != null &&
        marketPriceUsd != null &&
        marketPriceUsd >= threshold) {
      return const SaleAdvice(sell: true, reason: SaleReason.price);
    }
    return const SaleAdvice(sell: false);
  }
}
