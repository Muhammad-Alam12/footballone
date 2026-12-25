/// Time zone name for the API's `tz` parameter, so that "a day" of matches
/// means the user's local calendar day rather than the UTC day.
///
/// Dart exposes only the UTC offset (and an abbreviation such as "PKT"), not
/// the IANA name, so whole-hour offsets map to the fixed `Etc/GMT±N` zones
/// (note the inverted sign: UTC+5 is `Etc/GMT-5`) and the few fractional
/// offsets map to a representative city zone. The offset is taken for the
/// requested day, so a day across a daylight-saving change still uses that
/// day's own offset.
String apiTimeZoneFor(DateTime localDay) =>
    apiTimeZoneForOffset(DateTime(localDay.year, localDay.month, localDay.day, 12).timeZoneOffset);

String apiTimeZoneForOffset(Duration offset) {
  final minutes = offset.inMinutes;
  if (minutes == 0) return 'UTC';
  if (minutes % 60 == 0) {
    final h = minutes ~/ 60;
    // Etc/GMT zones exist from -14 to +12.
    if (h >= -12 && h <= 14) return h > 0 ? 'Etc/GMT-$h' : 'Etc/GMT+${-h}';
  }
  const fractional = {
    -570: 'Pacific/Marquesas',
    -210: 'America/St_Johns',
    -150: 'America/St_Johns',
    210: 'Asia/Tehran',
    270: 'Asia/Kabul',
    330: 'Asia/Kolkata',
    345: 'Asia/Kathmandu',
    390: 'Asia/Yangon',
    525: 'Australia/Eucla',
    570: 'Australia/Darwin',
    630: 'Australia/Adelaide',
    765: 'Pacific/Chatham',
    825: 'Pacific/Chatham',
  };
  return fractional[minutes] ?? 'UTC';
}
