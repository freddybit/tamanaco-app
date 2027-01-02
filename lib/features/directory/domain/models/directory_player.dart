import '../../../../core/network/json_parsers.dart';
import '../../../profile/domain/models/player_profile.dart';

final class DirectoryClub {
  const DirectoryClub({required this.clubKey, required this.clubName});

  final int clubKey;
  final String clubName;

  factory DirectoryClub.fromJson(Map<String, Object?> json) {
    return DirectoryClub(
      clubKey: jsonInt(json['clubKey']),
      clubName: jsonString(json['clubName']),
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
    required this.rankingPoints,
    this.lastUpdate,
  });

  final int catKey;
  final String categoryName;
  final String? rankingName;
  final int rankingPoints;
  final String? lastUpdate;

  factory DirectoryCategory.fromJson(Map<String, Object?> json) {
    return DirectoryCategory(
      catKey: jsonInt(json['catKey']),
      categoryName: jsonString(json['categoryName']),
      rankingName: jsonNullableString(json['rankingName']),
      rankingPoints: jsonInt(json['rankingPoints'] ?? json['rankingPosition']),
      lastUpdate: jsonNullableString(json['lastUpdate']),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'catKey': catKey,
        'categoryName': categoryName,
        'rankingName': rankingName,
        'rankingPoints': rankingPoints,
        'lastUpdate': lastUpdate,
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
    this.photoTwoUrl,
    required this.clubs,
    required this.tennisCategories,
    this.stats,
  });

  final int profileKey;
  final String fullName;
  final String sex;
  final int? age;
  final String? photoOneUrl;
  final String? photoTwoUrl;
  final List<DirectoryClub> clubs;
  final List<DirectoryCategory> tennisCategories;
  final PlayerStats? stats;

  factory DirectoryPlayer.fromJson(Map<String, Object?> json) {
    final statsRaw = jsonMap(json['stats']);

    return DirectoryPlayer(
      profileKey: jsonInt(json['profileKey']),
      fullName: jsonString(json['fullName']),
      sex: jsonString(json['sex']),
      age: jsonNullableInt(json['age']),
      photoOneUrl: jsonNullableString(json['photoOneUrl']),
      photoTwoUrl: jsonNullableString(json['photoTwoUrl']),
      clubs: jsonMapList(json['clubs'])
          .map(DirectoryClub.fromJson)
          .toList(growable: false),
      tennisCategories: jsonMapList(json['tennisCategories'])
          .map(DirectoryCategory.fromJson)
          .toList(growable: false),
      stats: statsRaw != null ? PlayerStats.fromJson(statsRaw) : null,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'profileKey': profileKey,
        'fullName': fullName,
        'sex': sex,
        'age': age,
        'photoOneUrl': photoOneUrl,
        'photoTwoUrl': photoTwoUrl,
        'clubs': clubs.map((c) => c.toJson()).toList(growable: false),
        'tennisCategories':
            tennisCategories.map((c) => c.toJson()).toList(growable: false),
        'stats': stats?.toJson(),
      };
}
