import 'package:digimon_cartas/domain/card_code.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('finds codes of every kind inside other text', () {
    expect(findCardCodes('Taiki Kudo BT10-087 R'), ['BT10-087']);
    expect(findCardCodes('EX13-035\nST1-01\nP-035\nLM-012\nRB1-005'), [
      'EX13-035',
      'ST1-01',
      'P-035',
      'LM-012',
      'RB1-005',
    ]);
  });

  test('repairs common reading mistakes', () {
    expect(findCardCodes('bt1O - O87'), ['BT10-087']);
    expect(findCardCodes('BTI0–087'), ['BT10-087']);
    expect(findCardCodes('STl-Ol'), ['ST1-01']);
  });

  test('lists each code once and ignores other text', () {
    expect(findCardCodes('BT10-087 BT10-087'), ['BT10-087']);
    expect(findCardCodes('DP 13000 Lv.6 2020-2026 STOP-100'), isEmpty);
  });
}
