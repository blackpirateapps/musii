import 'dart:io';
import 'dart:typed_data' show BytesBuilder;
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';

import '../domain/musii_profile.dart';

String? avatarInitial(String name) {
  final meaningful = RegExp(r'[\p{L}\p{N}\p{S}]', unicode: true);
  for (final grapheme in name.characters) {
    if (meaningful.hasMatch(grapheme)) return grapheme.toUpperCase();
  }
  return null;
}

class MusiiAvatar extends StatelessWidget {
  const MusiiAvatar({
    super.key,
    required this.displayName,
    this.profile,
    this.image,
    this.headers = const {},
    this.size = 40,
    this.legacyColor,
    this.label,
  });

  final String displayName;
  final MusiiProfile? profile;
  final Uri? image;
  final Map<String, String> headers;
  final double size;
  final Color? legacyColor;
  final String? label;

  static const _colors = [
    Color(0xff81416d),
    Color(0xff5d438c),
    Color(0xff355c8b),
    Color(0xff246954),
    Color(0xff93404d),
    Color(0xff7d542f),
  ];

  Color get _background {
    final id = profile?.userId;
    if (id == null) return legacyColor ?? _colors.first;
    final index = id.codeUnits.fold(
      0,
      (sum, unit) => (sum * 31 + unit) % _colors.length,
    );
    return _colors[index];
  }

  Widget _placeholder() {
    final initial = avatarInitial(displayName);
    return ColoredBox(
      color: _background,
      child: Center(
        child: Padding(
          padding: EdgeInsets.all(size * .18),
          child: initial == null
              ? Icon(
                  CupertinoIcons.person_fill,
                  color: CupertinoColors.white,
                  size: size * .45,
                )
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    initial,
                    style: TextStyle(
                      fontSize: size * .47,
                      color: CupertinoColors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final uri = image;
    final avatar = SizedBox.square(
      dimension: size,
      child: ClipOval(
        child: uri == null
            ? _placeholder()
            : Image(
                image: PrivateMusiiAvatarImage(
                  uri.toString(),
                  headers: headers,
                ),
                fit: BoxFit.cover,
                frameBuilder: (_, child, frame, synchronous) =>
                    synchronous || frame != null ? child : _placeholder(),
                errorBuilder: (_, _, _) => _placeholder(),
              ),
      ),
    );
    return label == null
        ? ExcludeSemantics(child: avatar)
        : Semantics(
            container: true,
            image: true,
            label: label,
            child: ExcludeSemantics(child: avatar),
          );
  }
}

/// Flutter's standard NetworkImage key uses the URL and scale. Include the
/// authorization scope for private avatars so images cannot be reused after
/// switching rooms or accounts.
class PrivateMusiiAvatarImage extends ImageProvider<PrivateMusiiAvatarImage> {
  const PrivateMusiiAvatarImage(this.url, {required this.headers});

  final String url;
  final Map<String, String> headers;

  @override
  Future<PrivateMusiiAvatarImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    PrivateMusiiAvatarImage key,
    ImageDecoderCallback decode,
  ) {
    return MultiFrameImageStreamCompleter(codec: key._load(decode), scale: 1);
  }

  static final _client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 8);

  Future<ui.Codec> _load(ImageDecoderCallback decode) async {
    const timeout = Duration(seconds: 8);
    final uri = Uri.parse(url);
    if (uri.scheme != 'https' &&
        !const {'localhost', '127.0.0.1', '::1'}.contains(uri.host)) {
      throw const FormatException('Musii avatar requires HTTPS.');
    }
    final request = await _client.getUrl(uri).timeout(timeout);
    request.followRedirects = false;
    headers.forEach(request.headers.set);
    final response = await request.close().timeout(timeout);
    if (response.statusCode != HttpStatus.ok ||
        response.headers.contentType?.mimeType != 'image/png') {
      await response.drain<void>().timeout(timeout);
      throw const FormatException('Musii avatar is unavailable.');
    }
    final bytes = BytesBuilder();
    await for (final chunk in response.timeout(timeout)) {
      if (bytes.length + chunk.length > 280 * 1024) {
        throw const FormatException('Musii avatar is too large.');
      }
      bytes.add(chunk);
    }
    return decode(await ui.ImmutableBuffer.fromUint8List(bytes.takeBytes()));
  }

  @override
  bool operator ==(Object other) =>
      other is PrivateMusiiAvatarImage &&
      other.url == url &&
      other.headers['Authorization'] == headers['Authorization'] &&
      other.headers['X-Musii-Room'] == headers['X-Musii-Room'];

  @override
  int get hashCode =>
      Object.hash(url, headers['Authorization'], headers['X-Musii-Room']);
}
