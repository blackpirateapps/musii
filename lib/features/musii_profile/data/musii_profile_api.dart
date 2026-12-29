import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../../core/error/failures.dart';
import '../../../core/result/result.dart';
import '../domain/musii_profile.dart';

class MusiiProfileApi implements MusiiProfileRepository {
  MusiiProfileApi(this.origin, {http.Client? client})
    : _client = client ?? http.Client();

  final Uri origin;
  final http.Client _client;
  static const _timeout = Duration(seconds: 12);

  @override
  Uri avatarUri(MusiiProfile profile) =>
      origin.replace(path: profile.avatarPath);

  @override
  Future<Result<ProfileJson, AppFailure>> request(
    ProfileOperation operation, {
    String? token,
    ProfileJson? data,
    Uint8List? image,
  }) async {
    try {
      if (origin.scheme != 'https' &&
          !const {'localhost', '127.0.0.1', '::1'}.contains(origin.host)) {
        return const Result.failure(
          NetworkFailure(
            'Musii Profile requires HTTPS.',
            technicalDetails: 'NOT_FOUND',
          ),
        );
      }
      final request = http.Request(
        operation.read ? 'GET' : 'POST',
        origin.replace(path: '/api/v1/profiles/${operation.path}'),
      )..followRedirects = false;
      if (token != null) request.headers['Authorization'] = 'Bearer $token';
      if (data?['avatarRevision'] case final int revision) {
        request.headers['X-Musii-Avatar-Revision'] = revision.toString();
      }
      if (image != null) {
        request.headers['Content-Type'] = 'image/png';
        request.bodyBytes = image;
      } else if (data != null) {
        request.headers['Content-Type'] = 'application/json';
        request.body = jsonEncode(data);
      }
      final response = await _client.send(request).timeout(_timeout);
      final bytes = BytesBuilder();
      await for (final chunk in response.stream.timeout(_timeout)) {
        if (bytes.length + chunk.length > 16 * 1024) {
          throw const FormatException('Invalid profile response.');
        }
        bytes.add(chunk);
      }
      final payload = jsonDecode(utf8.decode(bytes.takeBytes())) as ProfileJson;
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return Result.success(payload);
      }
      return Result.failure(_failure(payload['code'] as String?));
    } catch (_) {
      return const Result.failure(
        NetworkFailure(
          'Could not reach Musii Profile. Check your connection and try again.',
        ),
      );
    }
  }

  AppFailure _failure(String? code) {
    final message = switch (code) {
      'INVALID_CREDENTIALS' => 'The username or password is incorrect.',
      'SIGN_IN_REQUIRED' => 'Your Musii session has ended. Sign in again.',
      'INCORRECT_PASSWORD' => 'The current password is incorrect.',
      'INVALID_USERNAME' => 'Choose a valid username.',
      'INVALID_NAME' => 'Use 1–24 visible characters for your display name.',
      'INVALID_PASSWORD' => passwordHelp,
      'USERNAME_TAKEN' => 'That username is already taken.',
      'USERNAME_COOLDOWN' => 'You can change your username once an hour.',
      'PROFILE_CHANGED' => 'Your profile changed. Refresh and try again.',
      'CONFIRM_USERNAME' => 'Enter your current username to confirm deletion.',
      'MESSAGE_TOO_LARGE' ||
      'INVALID_AVATAR' => 'Choose a smaller, supported photo.',
      'RATE_LIMITED' => 'Too many attempts. Try again in a minute.',
      'PROVISION_EXPIRED' => 'Account setup expired. Retry setup in a Jam.',
      'ROOM_ENDED' || 'INVALID_CREDENTIAL' || 'MEMBERSHIP_ALREADY_CLAIMED' =>
        'Account setup needs a current Jam membership.',
      _ => 'Musii Profile is temporarily unavailable. Try again.',
    };
    return code == 'SIGN_IN_REQUIRED' || code == 'INVALID_CREDENTIALS'
        ? AuthenticationFailure(message, technicalDetails: code)
        : NetworkFailure(message, technicalDetails: code);
  }

  @override
  void close() => _client.close();
}
