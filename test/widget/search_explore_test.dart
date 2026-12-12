import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:musii/app/bootstrap/providers.dart';
import 'package:musii/core/database/app_database.dart';
import 'package:musii/core/storage/secure_credential_store.dart';
import 'package:musii/features/library/presentation/widgets/home_sections.dart';
import 'package:musii/features/playback/domain/entities/playback_state.dart';
import 'package:musii/features/search/presentation/pages/search_page.dart';
import 'package:musii/features/search/presentation/widgets/explore_tiles.dart';
import 'package:musii/features/youtube_music/data/youtube_music_account_repository.dart';
import 'package:musii/features/youtube_music/data/youtube_music_client.dart';

const _channel = MethodChannel('musii/youtube_music');
const _cookie = 'SAPISID=widget-test';
const _track = {'videoId': 'abcdefghijk', 'title': 'Trending track', 'rank': 7};
const _album = {
  'browseId': 'MPREalbum',
  'kind': 'albums',
  'title': 'Public album',
};

void main() {
  testWidgets('Explore opens releases, mood results, and regional charts', (
    tester,
  ) async {
    final requests = await _openSearch(tester);
    expect(find.byType(ExploreTiles), findsOneWidget);
    expect(find.text('Podcasts'), findsNothing);
    expect(find.text('Public album'), findsOneWidget);
    expect(find.text('Chill'), findsOneWidget);
    expect(find.text('Trending track'), findsOneWidget);
    expect(find.text('7'), findsOneWidget);

    await tester.tap(find.text('New Releases'));
    await tester.pumpAndSettle();
    expect(find.text('New Release Mix'), findsOneWidget);
    expect(find.text('Albums & singles'), findsOneWidget);
    expect(find.text('Music videos'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Chill'));
    await tester.pumpAndSettle();
    expect(find.text('Chill playlist'), findsOneWidget);
    expect(requests.last['params'], 'chill-params');
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(CupertinoButton, 'Moods & Genres'));
    await tester.pumpAndSettle();
    expect(find.text('Moods & moments'), findsOneWidget);
    expect(find.text('Genres'), findsOneWidget);
    expect(find.text('Bengali'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Charts'));
    await tester.pumpAndSettle();
    expect(find.text('Video charts'), findsOneWidget);
    expect(find.text('United States charts'), findsOneWidget);
    expect(find.text('Top artists'), findsOneWidget);
    expect(find.text('Chart artist'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);

    await tester.tap(find.text('United States'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(CupertinoSearchTextField).last, 'ind');
    await tester.pumpAndSettle();
    await tester.tap(find.text('India'));
    await tester.pumpAndSettle();
    expect(find.text('India charts'), findsOneWidget);
    expect(find.text('Languages'), findsOneWidget);
    expect(find.text('Top Weekly Videos Bengali'), findsOneWidget);
    expect(find.text('United States charts'), findsNothing);
    expect(requests.last['region'], 'IN');
    expect(tester.takeException(), isNull);
  });

  testWidgets('Explore uses the verified account and clears it on sign-out', (
    tester,
  ) async {
    final requests = await _openSearch(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(SearchPage)),
    );
    expect(find.text('Public album'), findsOneWidget);
    await container.read(youtubeMusicAccountProvider.notifier).signIn();
    await tester.pumpAndSettle();
    expect(find.text('Personal album'), findsOneWidget);
    expect(find.text('Public album'), findsNothing);
    expect(
      requests
          .where((request) => request['cookie'] == _cookie)
          .map((request) => request['feed']),
      unorderedEquals(['overview', 'moods']),
    );

    await tester.tap(find.text('Charts'));
    await tester.pumpAndSettle();
    expect(requests.last['feed'], 'charts');
    expect(requests.last.containsKey('cookie'), isFalse);
    await tester.pageBack();
    await tester.pumpAndSettle();

    final trending = find.widgetWithText(HomeSectionHeader, 'Trending');
    await tester.tap(
      find.descendant(of: trending, matching: find.text('See All')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Personal trending track'), findsOneWidget);

    await container.read(youtubeMusicAccountProvider.notifier).signOut();
    await tester.pumpAndSettle();
    expect(find.text('Personal trending track'), findsNothing);
    expect(find.text('Trending track'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.text('Personal album'), findsNothing);
    expect(find.text('Public album'), findsOneWidget);
    expect(requests.last.containsKey('cookie'), isFalse);
  });
}

Future<List<Map<Object?, Object?>>> _openSearch(WidgetTester tester) async {
  tester.view.physicalSize = const Size(430, 1400);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.localeTestValue = const Locale('en', 'US');
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearLocaleTestValue);
  final database = AppDatabase(NativeDatabase.memory());
  addTearDown(database.close);
  final requests = <Map<Object?, Object?>>[];
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(_channel, (call) async {
    if (call.method == 'signIn') return {'name': 'Listener', 'cookie': _cookie};
    expect(call.method, 'getExplore');
    final args = call.arguments as Map<Object?, Object?>;
    requests.add(args);
    final isIndia = args['region'] == 'IN';
    final sections = switch (args['feed']) {
      'overview' => [
        {
          'browseId': 'FEmusic_new_releases_albums',
          'collections': [
            if (args['cookie'] == _cookie)
              {..._album, 'title': 'Personal album'}
            else
              _album,
          ],
        },
        {
          'browseId': 'VLOLAtrending',
          'tracks': [
            if (args['cookie'] == _cookie)
              {..._track, 'title': 'Personal trending track'}
            else
              _track,
            for (var index = 0; index < 5; index++)
              {
                'videoId': 'abcdefghi0$index',
                'title': 'Trending track ${index + 2}',
                'rank': 8 + index,
              },
          ],
        },
      ],
      'releases' => [
        {
          'collections': [
            {
              'browseId': 'VLRDnew',
              'kind': 'playlists',
              'title': 'New Release Mix',
            },
          ],
        },
        {
          'title': 'Albums & singles',
          'collections': [_album],
        },
        {
          'title': 'Music videos',
          'tracks': [_track],
        },
      ],
      'moods' => [
        {
          'title': 'Moods & moments',
          'moods': [
            {'title': 'Chill', 'params': 'chill-params'},
          ],
        },
        {
          'title': 'Genres',
          'moods': [
            {'title': 'Bengali', 'params': 'bengali-params'},
          ],
        },
      ],
      'mood' => [
        {
          'title': 'Playlists',
          'collections': [
            {
              'browseId': 'VLchill',
              'kind': 'playlists',
              'title': 'Chill playlist',
            },
          ],
        },
      ],
      'charts' => [
        {
          'title': 'Video charts',
          'collections': [
            {
              'browseId': 'VLtrending',
              'kind': 'playlists',
              'title': isIndia ? 'India charts' : 'United States charts',
            },
          ],
        },
        if (isIndia)
          {
            'title': 'Languages',
            'collections': [
              {
                'browseId': 'VLbengali',
                'kind': 'playlists',
                'title': 'Top Weekly Videos Bengali',
              },
            ],
          },
        {
          'title': 'Top artists',
          'collections': [
            {
              'browseId': 'UCartist',
              'kind': 'artists',
              'title': 'Chart artist',
              'rank': 2,
            },
          ],
        },
      ],
      _ => throw StateError('Unexpected feed'),
    };
    return {
      'sections': sections,
      if (args['feed'] == 'charts')
        'regions': [
          {'code': 'US', 'name': 'United States'},
          {'code': 'IN', 'name': 'India'},
          {'code': 'ZZ', 'name': 'Global'},
        ],
    };
  });
  addTearDown(() => messenger.setMockMethodCallHandler(_channel, null));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(database),
        youtubeMusicAccountRepositoryProvider.overrideWithValue(
          YouTubeMusicAccountRepository(
            InMemoryCredentialStore(),
            const YouTubeMusicClient(_channel),
          ),
        ),
        playerStateProvider.overrideWith(
          (_) => Stream.value(const PlayerStateSnapshot()),
        ),
      ],
      child: const CupertinoApp(home: SearchPage()),
    ),
  );
  await tester.pumpAndSettle();
  return requests;
}
