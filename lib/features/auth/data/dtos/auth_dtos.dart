import '../../domain/models/auth_user.dart';

final class LoginRequestDto {
  const LoginRequestDto({
    required this.identifier,
    required this.password,
  });

  final String identifier;
  final String password;

  Map<String, Object?> toJson() => <String, Object?>{
        'identifier': identifier.trim(),
        'password': password,
      };
}

final class LoginResponseDto {
  const LoginResponseDto({
    required this.accessToken,
    required this.expiresIn,
    required this.user,
  });

  final String accessToken;
  final String expiresIn;
  final AuthUser user;

  factory LoginResponseDto.fromJson(Map<String, Object?> json) {
    final userRaw = json['user'];
    if (userRaw is! Map<String, Object?>) {
      throw const FormatException('La respuesta de autenticación no incluye usuario.');
    }
    final token = json['accessToken'];
    if (token is! String || token.isEmpty) {
      throw const FormatException('La respuesta de autenticación no incluye accessToken.');
    }

    return LoginResponseDto(
      accessToken: token,
      expiresIn: (json['expiresIn'] as String?) ?? '',
      user: AuthUser.fromJson(userRaw),
    );
  }
}

final class UpdateMyEmailRequestDto {
  const UpdateMyEmailRequestDto({
    required this.currentPassword,
    required this.newEmail,
  });

  final String currentPassword;
  final String newEmail;

  Map<String, Object?> toJson() => <String, Object?>{
        'currentPassword': currentPassword,
        'newEmail': newEmail.trim(),
      };
}

final class UpdateMyPasswordRequestDto {
  const UpdateMyPasswordRequestDto({
    required this.currentPassword,
    required this.newPassword,
  });

  final String currentPassword;
  final String newPassword;

  Map<String, Object?> toJson() => <String, Object?>{
        'currentPassword': currentPassword,
        'newPassword': newPassword,
      };
}
