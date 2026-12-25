import '../../core/utils/json.dart';

class Transfer {
  const Transfer({
    required this.playerSlug,
    required this.playerName,
    this.photo,
    this.position,
    this.from,
    this.fromSlug,
    this.to,
    this.toSlug,
    this.date,
    this.feeEur,
  });

  final String playerSlug;
  final String playerName;
  final String? photo;
  final String? position;
  final String? from;
  final String? fromSlug;
  final String? to;
  final String? toSlug;
  final DateTime? date;
  final int? feeEur;

  factory Transfer.fromJson(Map<String, dynamic> j) => Transfer(
    playerSlug: asString(j['slug']) ?? '',
    playerName: asString(j['name']) ?? 'Unknown',
    photo: asString(j['photo']),
    position: asString(j['position']),
    from: asString(j['from']),
    fromSlug: asString(j['from_slug']),
    to: asString(j['to']),
    toSlug: asString(j['to_slug']),
    date: parseApiDate(j['date']),
    feeEur: asInt(j['fee_eur']),
  );
}

class TransferSeason {
  const TransferSeason({required this.label, this.transfers, this.topFeeEur});

  final String label;
  final int? transfers;
  final int? topFeeEur;

  factory TransferSeason.fromJson(Map<String, dynamic> j) => TransferSeason(
    label: asString(j['label']) ?? '',
    transfers: asInt(j['transfers']),
    topFeeEur: asInt(j['top_fee_eur']),
  );
}

/// Entry of `/v1/players` (most valuable players).
class ValuedPlayer {
  const ValuedPlayer({
    required this.slug,
    required this.name,
    this.position,
    this.photo,
    this.marketValueEur,
    this.asOf,
  });

  final String slug;
  final String name;
  final String? position;
  final String? photo;
  final int? marketValueEur;
  final DateTime? asOf;

  factory ValuedPlayer.fromJson(Map<String, dynamic> j) => ValuedPlayer(
    slug: asString(j['slug']) ?? '',
    name: asString(j['name']) ?? 'Unknown',
    position: asString(j['position']),
    photo: asString(j['photo']),
    marketValueEur: asInt(j['market_value_eur']),
    asOf: parseApiDate(j['as_of']),
  );
}
