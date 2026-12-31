import 'dart:convert';

enum LyricImageFormat {
  story('Story', 1920),
  square('Square', 1080),
  portrait('Portrait', 1350);

  const LyricImageFormat(this.label, this.height);

  static const width = 1080;
  final String label;
  final int height;
}

enum LyricImageStyle {
  gradient('Gradient'),
  artwork('Artwork'),
  minimal('Minimal'),
  nowPlaying('Now Playing');

  const LyricImageStyle(this.label);
  final String label;
}

enum LyricImagePalette {
  album('Album Colors'),
  indigo('Indigo'),
  forest('Forest'),
  plum('Plum');

  const LyricImagePalette(this.label);
  final String label;
}

class LyricImageOptions {
  const LyricImageOptions({
    this.format = LyricImageFormat.story,
    this.style = LyricImageStyle.gradient,
    this.palette = LyricImagePalette.album,
    this.thumbnail = true,
    this.light = false,
  });

  factory LyricImageOptions.decode(String? raw) {
    try {
      final json = jsonDecode(raw ?? '');
      if (json is Map<String, dynamic>) {
        return LyricImageOptions(
          format: _parse(LyricImageFormat.values, json['format']),
          style: _parse(LyricImageStyle.values, json['style']),
          palette: _parse(LyricImagePalette.values, json['palette']),
          thumbnail: json['thumbnail'] != false,
          light: json['light'] == true,
        );
      }
    } on FormatException {
      // Older installs and invalid settings use the same defaults.
    }
    return const LyricImageOptions();
  }

  static T _parse<T extends Enum>(List<T> values, Object? name) => values
      .firstWhere((choice) => choice.name == name, orElse: () => values.first);

  final LyricImageFormat format;
  final LyricImageStyle style;
  final LyricImagePalette palette;
  final bool thumbnail;
  final bool light;

  String encode() => jsonEncode({
    'format': format.name,
    'style': style.name,
    'palette': palette.name,
    'thumbnail': thumbnail,
    'light': light,
  });

  LyricImageOptions copyWith({
    LyricImageFormat? format,
    LyricImageStyle? style,
    LyricImagePalette? palette,
    bool? thumbnail,
    bool? light,
  }) => LyricImageOptions(
    format: format ?? this.format,
    style: style ?? this.style,
    palette: palette ?? this.palette,
    thumbnail: thumbnail ?? this.thumbnail,
    light: light ?? this.light,
  );
}
