import 'package:digimon_cartas/domain/sale.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const advisor = SaleAdvisor(priceThresholdUsd: 5);

  test('recommends selling excess copies', () {
    expect(
      advisor.advise(isExcess: true),
      const SaleAdvice(sell: true, reason: SaleReason.excess),
    );
  });

  test('recommends selling at or above the price threshold only', () {
    expect(
      advisor.advise(marketPriceUsd: 5),
      const SaleAdvice(sell: true, reason: SaleReason.price),
    );
    expect(advisor.advise(marketPriceUsd: 4.99).sell, isFalse);
    expect(advisor.advise().sell, isFalse);
  });

  test('has no price recommendation until a threshold is set', () {
    expect(const SaleAdvisor().advise(marketPriceUsd: 999).sell, isFalse);
  });

  test('the user decision beats the recommendation', () {
    expect(
      advisor.advise(isExcess: true, decision: const SaleDecision.keep()),
      const SaleAdvice(sell: false, reason: SaleReason.user),
    );
    expect(
      advisor.advise(decision: const SaleDecision.sell('not interested')),
      const SaleAdvice(sell: true, reason: SaleReason.user),
    );
  });
}
