/// Lower-cases and removes common diacritics so "Mbappé" matches "mbappe".
String foldText(String s) {
  const from = 'àáâãäåāăąçćčďèéêëēęěğìíîïıłñńňòóôõöøōőřśşšțťùúûüūůűýÿžźżß';
  const to = 'aaaaaaaaacccdeeeeeeegiiiiilnnnoooooooorsssttuuuuuuuyyzzzs';
  final lower = s.toLowerCase();
  final buffer = StringBuffer();
  for (final unit in lower.split('')) {
    final i = from.indexOf(unit);
    buffer.write(i >= 0 ? to[i] : unit);
  }
  return buffer.toString();
}
