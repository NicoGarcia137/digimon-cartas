/// Finds printed card codes, such as BT10-087, in text read from a photo.
///
/// The code is tiny and sits beside the card name, so the reading may glue
/// them together, lose the hyphen or take a B for an 8.
List<String> findCardCodes(String text) {
  const digit = '[0-9OIL]';
  final pattern = RegExp(
    '(?:'
    // Set codes may be glued to the name; their dash may be misread.
    '(BT|8T|EX|ST|RB|AD|LM)($digit{0,2})(?: ?[-–—_.·~] ?| )'
    // A lone P is too common to accept without a dash and a word start.
    '|(?<![A-Z0-9])(P)() ?[-–—] ?'
    ')'
    '($digit{2,3})(?![A-Z0-9])',
  );
  String digits(String read) =>
      read.replaceAll('O', '0').replaceAll(RegExp('[IL]'), '1');

  return {
    for (final match in pattern.allMatches(text.toUpperCase()))
      '${(match[1] ?? match[3]!).replaceFirst('8T', 'BT')}'
          '${digits(match[2] ?? '')}-${digits(match[5]!)}',
  }.toList();
}
