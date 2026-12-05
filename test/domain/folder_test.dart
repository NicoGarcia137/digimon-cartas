import 'package:digimon_cartas/domain/container.dart';
import 'package:digimon_cartas/domain/folder.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const spec = StorageContainer.folder(
    id: 'f',
    name: 'F',
    capacity: 27,
    pocketsPerPage: 9,
  );

  int slotOf(AddResult result) => (result as Stored).slot;

  test('up to 7 copies share one pocket and the 8th is excess', () {
    final folder = Folder(spec);
    for (var i = 1; i <= 7; i++) {
      expect(slotOf(folder.add('BT1-010', group: 'a')), 0);
    }
    expect(folder.add('BT1-010', group: 'a'), isA<Excess>());
    expect(folder.pockets[0]!.count, 7);
    expect(folder.pockets.length, 1);
  });

  test('each group starts on a new page and fills its own gaps first', () {
    final folder = Folder(spec);
    expect(slotOf(folder.add('a1', group: 'a')), 0);
    expect(slotOf(folder.add('b1', group: 'b')), 9);
    expect(slotOf(folder.add('a2', group: 'a')), 1);
    expect(slotOf(folder.add('b2', group: 'b')), 10);
  });

  test('a group that fills its page continues on the next empty page', () {
    final folder = Folder(spec);
    for (var i = 0; i < 9; i++) {
      folder.add('a$i', group: 'a');
    }
    folder.add('b', group: 'b');
    expect(slotOf(folder.add('a9', group: 'a')), 18);
  });

  test('reports a full folder and stores nothing', () {
    final folder = Folder(spec);
    for (final group in ['a', 'b', 'c']) {
      folder.add(group, group: group);
    }
    expect(folder.add('d', group: 'd'), isA<NoRoom>());
    expect(folder.pockets.length, 3);
  });
}
