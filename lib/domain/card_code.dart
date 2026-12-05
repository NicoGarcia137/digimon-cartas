/// Finds printed card codes, such as BT10-087, in text read from a photo.
List<String> findCardCodes(String text) {
  const digit = '[0-9OIL]';
  final pattern = RegExp(
    '(?<![A-Z0-9])'
    '(BT|EX|ST|RB|AD|LM|P)($digit{0,2}) ?[-–—] ?($digit{2,3})'
    '(?![A-Z0-9])',
  );
  String digits(String read) =>
      read.replaceAll('O', '0').replaceAll(RegExp('[IL]'), '1');

  return {
    for (final match in pattern.allMatches(text.toUpperCase()))
      '${match[1]}${digits(match[2]!)}-${digits(match[3]!)}',
  }.toList();
}
