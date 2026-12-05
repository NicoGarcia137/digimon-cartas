import 'package:digimon_cartas/domain/container.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const folder480 = StorageContainer.folder(
    id: 'premium',
    name: 'Premium',
    capacity: 480,
    pocketsPerPage: 12,
  );
  const folder360 = StorageContainer.folder(
    id: 'appmon',
    name: 'Appmon',
    capacity: 360,
    pocketsPerPage: 9,
  );
  const box = StorageContainer.box(id: 'xros', name: 'Xros Heart');

  test('a 480 folder has 40 pages of 12 pockets', () {
    expect(folder480.pageCount, 40);
    expect(folder480.locate(0), const Location(page: 1, pocket: 1));
    expect(folder480.locate(11), const Location(page: 1, pocket: 12));
    expect(folder480.locate(12), const Location(page: 2, pocket: 1));
    expect(folder480.locate(479), const Location(page: 40, pocket: 12));
  });

  test('a 360 folder has 40 pages of 9 pockets', () {
    expect(folder360.pageCount, 40);
    expect(folder360.locate(9), const Location(page: 2, pocket: 1));
  });

  test('a box holds 400 cards and has no pages', () {
    expect(box.capacity, 400);
    expect(box.pageCount, isNull);
    expect(box.locate(0), isNull);
  });

  test('rejects a slot outside the capacity', () {
    expect(() => folder480.locate(480), throwsRangeError);
    expect(() => folder480.locate(-1), throwsRangeError);
    expect(() => box.locate(400), throwsRangeError);
  });
}
