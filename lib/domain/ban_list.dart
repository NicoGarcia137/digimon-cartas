/// Official English banned and restricted list, as announced on 2026-08-21.
///
/// Source: https://world.digimoncard.com/rule/restriction_card/
const banListDate = '2026-08-21';

const bannedCards = {'BT5-109', 'BT2-090', 'EX5-065', 'BT15-003'};

/// Only one copy per deck.
const restrictedCards = {
  'EX1-066', 'EX8-012', 'BT14-033', 'BT23-032', 'BT3-092', 'BT10-080',
  'EX5-059', 'EX5-061', 'BT1-090', 'BT6-104', 'BT13-110', 'BT16-011',
  'EX3-057', 'EX4-006', 'EX1-021', 'BT19-040', 'EX2-070', 'BT4-111',
  'BT17-069', 'BT4-104', 'P-029', 'P-030', 'BT11-033', 'ST9-09', 'EX4-030',
  'P-123', 'P-130', 'BT15-057', 'BT9-098', 'ST2-13', 'BT14-084', 'BT14-002',
  'BT15-102', 'EX5-015', 'EX5-018', 'EX5-062', 'BT13-012', 'BT2-069',
  'BT7-069', 'BT3-054', 'EX2-039', 'P-008', 'P-025', 'BT11-064', 'BT7-107',
  'BT10-009', 'BT7-038', 'BT7-064', 'BT2-047', 'BT3-103', 'BT6-100',
  'EX1-068', 'BT7-072', //
};

/// A deck holding the first card cannot hold any of the others.
const bannedPairs = {
  'EX2-007': {'EX7-064'},
  'BT20-037': {'BT17-035', 'EX8-037'},
};

/// Short note for a card on the list, or null.
String? banStatus(String code) {
  if (bannedCards.contains(code)) return 'Banned';
  if (restrictedCards.contains(code)) return 'Restricted to 1';
  for (final MapEntry(:key, :value) in bannedPairs.entries) {
    if (key == code) return 'Banned pair with ${value.join(', ')}';
    if (value.contains(code)) return 'Banned pair with $key';
  }
  return null;
}
