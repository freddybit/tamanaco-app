/// Immutable player summary embedded inside [AuthUser].
/// Mirrors `AuthPlayerSummary` from `api-tamanaco/src/auth/interfaces/auth.interfaces.ts`.
final class AuthPlayerSummary {
  const AuthPlayerSummary({
    required this.profileKey,
    required this.firstName,
    required this.firstLastname,
  });

  final int profileKey;
  final String firstName;
  final String firstLastname;

  factory AuthPlayerSummary.fromJson(Map<String, Object?> json) {
    return AuthPlayerSummary(
      profileKey: (json['profileKey'] as num?)?.toInt() ?? 0,
      firstName: (json['firstName'] as String?) ?? '',
      firstLastname: (json['firstLastname'] as String?) ?? '',
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'profileKey': profileKey,
        'firstName': firstName,
        'firstLastname': firstLastname,
      };
}

/// Authenticated user profile returned by `/auth/login`, `/auth/me`, and `/auth/me/email`.
final class AuthUser {
  const AuthUser({
    required this.profileKey,
    required this.email,
    required this.playerKey,
    required this.displayName,
    required this.roles,
    required this.permissions,
    required this.player,
  });

  final int profileKey;
  final String email;
  final int? playerKey;
  final String displayName;
  final List<String> roles;
  final List<String> permissions;
  final AuthPlayerSummary? player;

  bool hasPermission(String permission) => permissions.contains(permission);

  String get primaryRole => roles.isNotEmpty ? roles.first : 'PLAYER';

  factory AuthUser.fromJson(Map<String, Object?> json) {
    final rolesRaw = json['roles'];
    final permissionsRaw = json['permissions'];
    final playerRaw = json['player'];

    return AuthUser(
      profileKey: (json['profileKey'] as num?)?.toInt() ?? 0,
      email: (json['email'] as String?) ?? '',
      playerKey: (json['playerKey'] as num?)?.toInt(),
      displayName: (json['displayName'] as String?) ?? '',
      roles: rolesRaw is List<Object?>
          ? rolesRaw.whereType<String>().toList(growable: false)
          : const <String>[],
      permissions: permissionsRaw is List<Object?>
          ? permissionsRaw.whereType<String>().toList(growable: false)
          : const <String>[],
      player: playerRaw is Map<String, Object?>
          ? AuthPlayerSummary.fromJson(playerRaw)
          : null,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'profileKey': profileKey,
        'email': email,
        'playerKey': playerKey,
        'displayName': displayName,
        'roles': roles,
        'permissions': permissions,
        'player': player?.toJson(),
      };
}
