import '../../../profile/domain/models/player_profile.dart';

final class DirectoryClub {
  const DirectoryClub({required this.clubKey, required this.clubName});

  final int clubKey;
  final String clubName;

  factory DirectoryClub.fromJson(Map<String, Object?> json) {
    return DirectoryClub(
      clubKey: (json['clubKey'] as num?)?.toInt() ?? 0,
      clubName: (json['clubName'] as String?) ?? '',
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'clubKey': clubKey,
        'clubName': clubName,
      };
}

final class DirectoryCategory {
  const DirectoryCategory({
    required this.catKey,
    required this.categoryName,
    this.rankingName,
    required this.rankingPosition,
  });

  final int catKey;
  final String categoryName;
  final String? rankingName;
  final int rankingPosition;

  factory DirectoryCategory.fromJson(Map<String, Object?> json) {
    return DirectoryCategory(
      catKey: (json['catKey'] as num?)?.toInt() ?? 0,
      categoryName: (json['categoryName'] as String?) ?? '',
      rankingName: json['rankingName'] as String?,
      rankingPosition: (json['rankingPosition'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'catKey': catKey,
        'categoryName': categoryName,
        'rankingName': rankingName,
        'rankingPosition': rankingPosition,
      };
}

/// Public read-only sports directory entry.
/// Deliberately omits sensitive/document/financial fields in mobile UI.
final class DirectoryPlayer {
  const DirectoryPlayer({
    required this.profileKey,
    required this.fullName,
    required this.sex,
    this.age,
    this.photoOneUrl,
    required this.clubs,
    required this.tennisCategories,
    this.stats,
  });

  final int profileKey;
  final String fullName;
  final String sex;
  final int? age;
  final String? photoOneUrl;
  final List<DirectoryClub> clubs;
  final List<DirectoryCategory> tennisCategories;
  final PlayerStats? stats;

  factory DirectoryPlayer.fromJson(Map<String, Object?> json) {
    final clubsRaw = json['clubs'];
    final catsRaw = json['tennisCategories'];
    final statsRaw = json['stats'];

    return DirectoryPlayer(
      profileKey: (json['profileKey'] as num?)?.toInt() ?? 0,
      fullName: (json['fullName'] as String?) ?? '',
      sex: (json['sex'] as String?) ?? '',
      age: (json['age'] as num?)?.toInt(),
      photoOneUrl: json['photoOneUrl'] as String?,
      clubs: clubsRaw is List<Object?>
          ? clubsRaw
              .whereType<Map<String, Object?>>()
              .map(DirectoryClub.fromJson)
              .toList(growable: false)
          : const <DirectoryClub>[],
      tennisCategories: catsRaw is List<Object?>
          ? catsRaw
              .whereType<Map<String, Object?>>()
              .map(DirectoryCategory.fromJson)
              .toList(growable: false)
          : const <DirectoryCategory>[],
      stats: statsRaw is Map<String, Object?> ? PlayerStats.fromJson(statsRaw) : null,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'profileKey': profileKey,
        'fullName': fullName,
        'sex': sex,
        'age': age,
        'photoOneUrl': photoOneUrl,
        'clubs': clubs.map((c) => c.toJson()).toList(growable: false),
        'tennisCategories':
            tennisCategories.map((c) => c.toJson()).toList(growable: false),
        'stats': stats?.toJson(),
      };
}
