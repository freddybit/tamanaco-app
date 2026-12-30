/// Strict self-service update DTO matching `UpdateMyPlayerProfileDto`.
/// Never sends `playerKey`, `profileKey`, `ranking`, `roles`, or `isActive`.
final class UpdateMyProfileRequestDto {
  const UpdateMyProfileRequestDto({
    required this.firstName,
    this.secondName,
    required this.firstLastname,
    this.secondLastname,
    required this.sex,
    this.birthday,
  });

  final String firstName;
  final String? secondName;
  final String firstLastname;
  final String? secondLastname;
  final String sex;
  final String? birthday;

  Map<String, Object?> toJson() => <String, Object?>{
        'firstName': firstName.trim(),
        'secondName': _nullableTrim(secondName),
        'firstLastname': firstLastname.trim(),
        'secondLastname': _nullableTrim(secondLastname),
        'sex': sex.trim(),
        if (birthday != null && birthday!.trim().isNotEmpty)
          'birthday': birthday!.trim(),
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
