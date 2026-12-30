import '../../domain/models/player_profile.dart';

/// Strict self-service update DTO matching `UpdateMyPlayerProfileDto`.
/// Note: backend expects `identityDocuments` (plural) on PATCH `/players/me`.
/// Never sends `playerKey`, `profileKey`, `ranking`, `roles`, `emails`,
/// `tennisCategoriesKeys`, or `isActive`.
final class UpdateMyProfileRequestDto {
  const UpdateMyProfileRequestDto({
    required this.firstName,
    this.secondName,
    required this.firstLastname,
    this.secondLastname,
    required this.sex,
    this.birthday,
    this.placeKey,
    this.includePlaceKey = false,
    this.identityDocument,
    this.phones,
    this.clubsKeys,
  });

  final String firstName;
  final String? secondName;
  final String firstLastname;
  final String? secondLastname;
  final String sex;
  final String? birthday;
  final int? placeKey;
  final bool includePlaceKey;
  final PlayerIdentityDocument? identityDocument;
  final List<PlayerPhone>? phones;
  final List<int>? clubsKeys;

  Map<String, Object?> toJson() => <String, Object?>{
        'firstName': firstName.trim(),
        'secondName': _nullableTrim(secondName),
        'firstLastname': firstLastname.trim(),
        'secondLastname': _nullableTrim(secondLastname),
        'sex': sex.trim(),
        'birthday': _nullableTrim(birthday),
        if (includePlaceKey) 'place_placeKey': placeKey,
        if (identityDocument != null &&
            identityDocument!.docNumber.trim().isNotEmpty)
          'identityDocuments': identityDocument!.toJson(),
        if (phones != null)
          'phones': phones!.map((p) => p.toJson()).toList(growable: false),
        if (clubsKeys != null) 'clubsKeys': clubsKeys,
      };

  static String? _nullableTrim(String? value) {
    if (value == null) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}

/// Request DTO matching `DeactivateMyProfileDto` for `DELETE /players/me`.
final class DeactivateMyProfileRequestDto {
  const DeactivateMyProfileRequestDto({required this.currentPassword});

  final String currentPassword;

  Map<String, Object?> toJson() => <String, Object?>{
        'currentPassword': currentPassword,
      };
}
