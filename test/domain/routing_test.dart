import 'package:digimon_cartas/domain/routing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const greymon = CardInfo(
    code: 'BT10-008',
    name: 'Shoutmon',
    traits: ['Xros Heart', 'Mini Dragon'],
  );
  const training = CardInfo(code: 'P-035', name: 'Red Memory Boost!');

  const router = CardRouter(
    rules: [
      RoutingRule(
        field: RuleField.name,
        value: 'memory boost',
        containerId: 'premium',
      ),
      RoutingRule(
        field: RuleField.trait,
        value: 'xros heart',
        containerId: 'xros',
      ),
      RoutingRule(
        field: RuleField.code,
        value: 'BT10-008',
        containerId: 'other',
      ),
    ],
    fallbackContainerId: 'unsorted',
  );

  test('matches a name fragment ignoring case', () {
    expect(router.route(training), 'premium');
  });

  test('matches a trait ignoring case, and the first rule wins', () {
    expect(router.route(greymon), 'xros');
  });

  test('a code rule matches the whole code only', () {
    const byCode = CardRouter(
      rules: [
        RoutingRule(
          field: RuleField.code,
          value: 'bt1-01',
          containerId: 'a',
        ),
      ],
      fallbackContainerId: 'unsorted',
    );
    expect(byCode.route(const CardInfo(code: 'BT1-01', name: 'x')), 'a');
    expect(
      byCode.route(const CardInfo(code: 'BT1-010', name: 'x')),
      'unsorted',
    );
  });

  test('a card without a matching rule goes to the fallback', () {
    expect(
      router.route(const CardInfo(code: 'BT1-001', name: 'Yokomon')),
      'unsorted',
    );
  });

  test('a manual override beats the rules for that card only', () {
    const overridden = CardRouter(
      rules: [
        RoutingRule(
          field: RuleField.trait,
          value: 'Xros Heart',
          containerId: 'xros',
        ),
      ],
      overrides: {'BT10-008': 'premium'},
      fallbackContainerId: 'unsorted',
    );
    expect(overridden.route(greymon), 'premium');
    expect(
      overridden.route(
        const CardInfo(code: 'BT10-009', name: 'y', traits: ['Xros Heart']),
      ),
      'xros',
    );
  });

  test('an empty rule value matches nothing', () {
    const empty = CardRouter(
      rules: [
        RoutingRule(field: RuleField.name, value: '  ', containerId: 'a'),
      ],
      fallbackContainerId: 'unsorted',
    );
    expect(empty.route(training), 'unsorted');
  });
}
