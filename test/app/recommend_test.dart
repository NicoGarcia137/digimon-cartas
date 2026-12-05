import 'package:digimon_cartas/app/recommend.dart';
import 'package:flutter_test/flutter_test.dart';

MetaList list(String deck, Map<String, int> cards) =>
    MetaList(archetype: deck, event: 'Locals', cards: cards, names: const {});

void main() {
  final lists = [
    for (var i = 0; i < 18; i++) list('Olympos', {'BT1-001': 4, 'BT1-002': 4}),
    list('Olympos', {'BT1-003': 4, 'BT1-004': 4}),
    list('Rare Deck', {'BT2-001': 4, 'BT2-002': 4}),
    list('Other', {'BT3-001': 4}),
  ];
  const owned = {'BT1-003': 9, 'BT1-004': 1, 'BT2-001': 2};

  test('splits meta from off-meta by share of lists', () {
    final result = recommend(lists, owned);
    expect(result.where((r) => r.meta).map((r) => r.archetype), ['Olympos']);
    expect(
      result.where((r) => !r.meta).map((r) => r.archetype),
      containsAll(['Rare Deck', 'Other']),
    );
    expect(result.firstWhere((r) => r.meta).share, closeTo(19 / 21, 0.001));
  });

  test('picks the list you are closest to and says what is missing', () {
    final olympos = recommend(lists, owned).first;
    expect(olympos.have, 5);
    expect(olympos.total, 8);
    expect(olympos.missing, {'BT1-004': 3});
  });

  test('orders by how much you already own', () {
    final off = recommend(lists, owned).where((r) => !r.meta);
    expect(off.map((r) => r.archetype), ['Rare Deck', 'Other']);
  });

  test('has nothing to say without lists', () {
    expect(recommend(const [], owned), isEmpty);
  });
}
