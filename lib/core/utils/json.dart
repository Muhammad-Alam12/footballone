/// Tolerant JSON readers: the API mixes ints, floats and numeric strings
/// ("7.1", "64%") and omits fields for smaller competitions.
int? asInt(dynamic v) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) {
    final s = v.replaceAll('%', '').trim();
    return int.tryParse(s) ?? double.tryParse(s)?.round();
  }
  return null;
}

double? asDouble(dynamic v) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v.replaceAll('%', '').trim());
  return null;
}

String? asString(dynamic v) {
  if (v == null) return null;
  final s = v is String ? v : v.toString();
  return s.trim().isEmpty ? null : s;
}

bool asBool(dynamic v) => v == true || v == 1 || v == 'true';

Map<String, dynamic> asMap(dynamic v) {
  if (v is Map<String, dynamic>) return v;
  if (v is Map) return v.map((key, value) => MapEntry('$key', value));
  return const {};
}

List<dynamic> asList(dynamic v) => v is List ? v : const [];

List<T> listOf<T>(dynamic v, T Function(Map<String, dynamic> json) parse) =>
    asList(v).whereType<Map>().map((e) => parse(asMap(e))).toList();

final _dateRe = RegExp(r'(\d{4}-\d{2}-\d{2})');

/// Parses "2026-12-25 17:00:00+00" (UTC) and returns local time.
DateTime? parseApiDateTime(dynamic v) {
  final s = asString(v);
  if (s == null) return null;
  var normalized = s.trim().replaceFirst(' ', 'T');
  final tz = RegExp(r'([+-]\d{2})$').firstMatch(normalized);
  if (tz != null) normalized = '$normalized:00';
  final parsed = DateTime.tryParse(normalized);
  if (parsed != null) return parsed.toLocal();
  // Human strings like "Mon 2026-05-04 10:00 AM EDT (UTC-04:00)": keep the date.
  return parseApiDate(s);
}

/// Extracts the calendar date from any string containing YYYY-MM-DD.
DateTime? parseApiDate(dynamic v) {
  final s = asString(v);
  if (s == null) return null;
  final m = _dateRe.firstMatch(s);
  if (m == null) return null;
  return DateTime.tryParse(m.group(1)!);
}
