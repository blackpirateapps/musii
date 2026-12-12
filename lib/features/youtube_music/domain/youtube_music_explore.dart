import 'youtube_music_collection.dart';

enum YouTubeExploreFeed { overview, releases, charts, moods, mood }

typedef YouTubeMood = ({String title, String params});
typedef YouTubeChartRegion = ({String code, String name});

typedef YouTubeExploreSection<T> = ({
  String title,
  String? browseId,
  List<T> tracks,
  List<YouTubeMusicCollection> collections,
  List<YouTubeMood> moods,
  Map<String, int> ranks,
});

typedef YouTubeExplorePage<T> = ({
  List<YouTubeExploreSection<T>> sections,
  List<YouTubeChartRegion> regions,
});
