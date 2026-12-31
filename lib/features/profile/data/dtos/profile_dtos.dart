import '../../../../core/network/json_parsers.dart';
import '../../domain/models/player_profile.dart';

/// Request DTO matching `PresignUploadDto` for `POST /storage/presign-upload`.
final class PresignUploadRequestDto {
  const PresignUploadRequestDto({
    this.purpose = 'player-photo',
    this.contentType = 'image/webp',
    required this.fileSize,
  });

  final String purpose;
  final String contentType;
  final int fileSize;

  Map<String, Object?> toJson() => <String, Object?>{
        'purpose': purpose,
        'contentType': contentType,
        'fileSize': fileSize,
      };
}

/// Response DTO returned by `POST /storage/presign-upload`.
final class PresignUploadResponseDto {
  const PresignUploadResponseDto({
    required this.mediaKey,
    required this.objectKey,
    required this.uploadUrl,
    required this.publicUrl,
    required this.contentType,
    required this.expiresIn,
  });

  final int mediaKey;
  final String objectKey;
  final String uploadUrl;
  final String publicUrl;
  final String contentType;
  final int expiresIn;

  factory PresignUploadResponseDto.fromJson(Map<String, Object?> json) {
    return PresignUploadResponseDto(
      mediaKey: jsonInt(json['mediaKey']),
      objectKey: jsonString(json['objectKey']),
      uploadUrl: jsonString(json['uploadUrl']),
      publicUrl: jsonString(json['publicUrl']),
      contentType: jsonString(json['contentType'], 'image/webp'),
      expiresIn: jsonInt(json['expiresIn'], 300),
    );
  }
}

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
    this.photoOne,
    this.includePhotoOne = false,
    this.photoTwo,
    this.includePhotoTwo = false,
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
  final String? photoOne;
  final bool includePhotoOne;
  final String? photoTwo;
  final bool includePhotoTwo;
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
        if (includePhotoOne) 'photoOne': _nullableTrim(photoOne),
        if (includePhotoTwo) 'photoTwo': _nullableTrim(photoTwo),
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
