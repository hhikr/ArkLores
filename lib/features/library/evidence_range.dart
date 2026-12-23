/// Match complete semantic units. Line breaks within a unit are preserved.
(int, int)? locateExcerpt(
  List<String> rows, {
  required int start,
  required int end,
  required String quote,
  String before = '',
  String after = '',
}) {
  final length = end - start + 1;
  if (length < 1 || length > rows.length || quote.isEmpty) return null;
  final candidates = <int>[];
  for (var i = 0; i + length <= rows.length; i++) {
    if (quote.startsWith(rows[i]) &&
        rows.getRange(i, i + length).join('\n') == quote) {
      candidates.add(i);
    }
  }
  if (candidates.isEmpty) return null;
  final contextual = candidates
      .where((i) =>
          (before.isEmpty || (i > 0 && rows[i - 1] == before)) &&
          (after.isEmpty ||
              (i + length < rows.length && rows[i + length] == after)),)
      .toList();
  final at = candidates.length == 1
      ? candidates.single
      : contextual.length == 1
          ? contextual.single
          : contextual.contains(start)
              ? start
              : null;
  return at == null ? null : (at, at + length - 1);
}
