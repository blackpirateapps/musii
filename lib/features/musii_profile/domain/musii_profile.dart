import 'dart:convert';
import 'dart:typed_data';

import 'package:unorm_dart/unorm_dart.dart' as unicode;

import '../../../core/error/failures.dart';
import '../../../core/result/result.dart';

typedef ProfileJson = Map<String, dynamic>;

class MusiiProfile {
  const MusiiProfile({
    required this.userId,
    required this.displayName,
    required this.username,
    required this.hasAvatar,
    required this.avatarRevision,
    required this.profileRevision,
    this.hasPassword = false,
  });

  factory MusiiProfile.fromJson(ProfileJson json) => MusiiProfile(
    userId: json['userId'] as String,
    displayName: json['displayName'] as String,
    username: json['username'] as String,
    hasAvatar: json['hasAvatar'] as bool,
    avatarRevision: json['avatarRevision'] as int,
    profileRevision: json['profileRevision'] as int,
    hasPassword: json['hasPassword'] == true,
  );

  final String userId;
  final String displayName;
  final String username;
  final bool hasAvatar;
  final int avatarRevision;
  final int profileRevision;
  final bool hasPassword;

  ProfileJson toJson() => {
    'userId': userId,
    'displayName': displayName,
    'username': username,
    'hasAvatar': hasAvatar,
    'avatarRevision': avatarRevision,
    'profileRevision': profileRevision,
    'hasPassword': hasPassword,
  };

  String get avatarPath => '/api/v1/profiles/avatars/$userId/$avatarRevision';
}

class ProfileRoomAccess {
  const ProfileRoomAccess(this.roomId, this.credential);

  final String roomId;
  final String credential;

  ProfileJson toJson() => {'roomId': roomId, 'credential': credential};
}

enum ProfileOperation {
  capabilities('capabilities', read: true),
  renew('renew'),
  provision('provision'),
  link('link'),
  signIn('sign-in'),
  signOut('sign-out'),
  delete('delete'),
  displayName('display-name'),
  username('username'),
  availability('username-availability'),
  password('password'),
  avatar('avatar'),
  removeAvatar('remove-avatar');

  const ProfileOperation(this.path, {this.read = false});

  final String path;
  final bool read;
}

abstract interface class MusiiProfileRepository {
  Future<Result<ProfileJson, AppFailure>> request(
    ProfileOperation operation, {
    String? token,
    ProfileJson? data,
    Uint8List? image,
  });

  Uri avatarUri(MusiiProfile profile);
  void close();
}

final _badName = RegExp(
  r'[\x00-\x1f\x7f-\x9f\p{Cf}\p{Cs}\p{Zl}\p{Zp}]',
  unicode: true,
);
final _visibleName = RegExp(r'[^\p{White_Space}\p{Cf}\p{M}]', unicode: true);

String? validateProfileName(String input) {
  final name = unicode.nfc(input.trim());
  final visible = name.replaceAll(RegExp(r'[\u200c\u200d]'), '');
  if (name.runes.length > 24 ||
      utf8.encode(name).length > 96 ||
      _badName.hasMatch(visible) ||
      !_visibleName.hasMatch(visible)) {
    return 'Use 1–24 visible characters. Spaces within a name are allowed.';
  }
  return null;
}

String normalizeMusiiUsername(String input) =>
    input.trim().replaceFirst(RegExp(r'^@'), '').toLowerCase();

String? validateMusiiUsername(String input) {
  final name = normalizeMusiiUsername(input);
  if (!RegExp(r'^[a-z0-9_]{3,24}$').hasMatch(name)) {
    return 'Use 3–24 letters, numbers or underscores.';
  }
  if (const {
    'admin',
    'administrator',
    'musii',
    'support',
    'system',
    'moderator',
    'staff',
    'root',
    'official',
  }.contains(name)) {
    return 'This username is reserved.';
  }
  return null;
}

const passwordHelp = 'Use at least 15 characters and at most 1,024 bytes.';

String? validateMusiiPassword(String input, {bool newPassword = false}) =>
    input.isEmpty ||
        (newPassword && input.runes.length < 15) ||
        utf8.encode(input).length > 1024
    ? (newPassword ? passwordHelp : 'Enter your password.')
    : null;
