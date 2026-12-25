/// Season labels as the API gives them: "2026/2027" for split seasons and
/// "2026" for calendar-year competitions (MLS, Brazil, Nordic leagues). Some
/// competitions list both kinds, and the API does not always list them in
/// order, so the app sorts them itself.
class SeasonLabel {
  SeasonLabel._(this.label, this.startYear, this.endYear);

  final String label;
  final int startYear;
  final int endYear;

  static SeasonLabel? parse(String label) {
    final s = label.trim();
    final split = RegExp(r'^(\d{4})\s*[/-]\s*(\d{2,4})$').firstMatch(s);
    if (split != null) {
      final start = int.parse(split.group(1)!);
      var end = int.parse(split.group(2)!);
      if (end < 100) end += (start ~/ 100) * 100;
      return SeasonLabel._(s, start, end);
    }
    final year = RegExp(r'^(\d{4})$').firstMatch(s);
    if (year != null) {
      final y = int.parse(year.group(1)!);
      return SeasonLabel._(s, y, y);
    }
    return null;
  }
}

/// Newest first: by end year, then by start year (so "2026" comes before
/// "2025/2026"). Unparseable labels go last, in their original order.
List<String> sortSeasons(Iterable<String> labels) {
  final parsed = <SeasonLabel>[];
  final other = <String>[];
  final seen = <String>{};
  for (final l in labels) {
    if (l.trim().isEmpty || !seen.add(l)) continue;
    final p = SeasonLabel.parse(l);
    p == null ? other.add(l) : parsed.add(p);
  }
  parsed.sort((a, b) {
    final e = b.endYear.compareTo(a.endYear);
    return e != 0 ? e : b.startYear.compareTo(a.startYear);
  });
  return [...parsed.map((p) => p.label), ...other];
}

/// The season in progress (or the latest one) on [now]: the newest season
/// that has already started. A season that starts in a future year is
/// skipped. Returns null for an empty list.
String? currentSeason(Iterable<String> labels, {DateTime? now}) {
  final sorted = sortSeasons(labels);
  if (sorted.isEmpty) return null;
  final year = (now ?? DateTime.now()).year;
  for (final l in sorted) {
    final p = SeasonLabel.parse(l);
    if (p != null && p.startYear <= year) return l;
  }
  return sorted.first;
}
