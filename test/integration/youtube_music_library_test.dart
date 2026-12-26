import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:musii/app/bootstrap/providers.dart';
import 'package:musii/core/database/app_database.dart';
import 'package:musii/core/error/failures.dart';
import 'package:musii/core/storage/secure_credential_store.dart';
import 'package:musii/features/library/presentation/providers/library_feed_provider.dart';
import 'package:musii/features/library/domain/entities/music_entities.dart';
import 'package:musii/features/youtube_music/data/youtube_music_account_repository.dart';
import 'package:musii/features/youtube_music/data/youtube_music_client.dart';
import 'package:musii/features/youtube_music/data/youtube_music_repository.dart';
import 'package:musii/features/youtube_music/domain/youtube_music_collection.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('test/youtube_music_library');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  const album = (
    category: YouTubeMusicCategory.albums,
    browseId: 'MPRE_album',
    title: 'Album',
    subtitle: 'Artist',
    artworkUrl: 'https://lh3.googleusercontent.com/cover',
  );
  const artist = (
    category: YouTubeMusicCategory.artists,
    browseId: 'UC_artist',
    title: 'Artist',
    subtitle: null,
    artworkUrl: null,
  );
  const playlist = (
    category: YouTubeMusicCategory.playlists,
    browseId: 'VLplaylist',
    title: 'Playlist',
    subtitle: null,
    artworkUrl: null,
  );
  const playlistId = 'OLAK5uy_album';

  test(
    'a linked playlist creates remotely and mirrors new tracks once',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      const client = YouTubeMusicClient(channel);
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(database),
          youtubeMusicClientProvider.overrideWithValue(client),
          youtubeMusicAccountRepositoryProvider.overrideWithValue(
            YouTubeMusicAccountRepository(
              InMemoryCredentialStore({
                'youtube_music_session':
                    '{"name":"Listener","cookie":"SAPISID=fixture"}',
              }),
              client,
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      final tracks = [
        for (final videoId in ['abcdefghijk', 'lmnopqrstuv', '0123456789a'])
          Track(
            id: 'youtube_$videoId',
            youtubeVideoId: videoId,
            sourceId: 'source_youtube_music',
            title: videoId,
            normalizedTitle: videoId,
          ),
      ];
      await container.read(youtubeMusicRepositoryProvider).saveTracks(tracks);
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        expect(call.arguments['cookie'], 'SAPISID=fixture');
        if (call.method == 'createPrivatePlaylist') {
          expect(call.arguments['title'], 'Private mix');
          expect(call.arguments['videoId'], tracks[0].youtubeVideoId);
          return {'playlistId': 'PL_fixture'};
        }
        expect(call.method, 'addToPlaylist');
        expect(call.arguments['playlistId'], 'PL_fixture');
        if (call.arguments['videoId'] == tracks[2].youtubeVideoId) {
          throw PlatformException(code: 'network');
        }
        return <String, Object>{};
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final playlists = container.read(playlistRepositoryProvider);
      final result = await playlists.createPlaylist(
        'Private mix',
        initialTrackId: tracks[0].id,
        syncWithYouTubeMusic: true,
      );
      final id = result.dataOrNull!;
      expect(
        (await playlists.watchPlaylists().first).single.youtubePlaylistId,
        'PL_fixture',
      );
      final additions = await Future.wait([
        playlists.addTrackToPlaylist(id, tracks[1].id),
        playlists.addTrackToPlaylist(id, tracks[1].id),
      ]);
      expect(additions.every((result) => result.isSuccess), isTrue);
      expect(
        (await playlists.addTrackToPlaylist(id, tracks[2].id)).failureOrNull,
        isA<NetworkFailure>(),
      );
      expect(
        (await playlists.watchPlaylistTracks(id).first).map(
          (track) => track.id,
        ),
        [tracks[0].id, tracks[1].id],
      );
      expect(calls.map((call) => call.method), [
        'createPrivatePlaylist',
        'addToPlaylist',
        'addToPlaylist',
      ]);
    },
  );

  test('the like setting mirrors later YouTube likes and unlikes', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    const client = YouTubeMusicClient(channel);
    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(database),
        youtubeMusicClientProvider.overrideWithValue(client),
        youtubeMusicAccountRepositoryProvider.overrideWithValue(
          YouTubeMusicAccountRepository(
            InMemoryCredentialStore({
              'youtube_music_session':
                  '{"name":"Listener","cookie":"SAPISID=fixture"}',
            }),
            client,
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    const videoId = 'dQw4w9WgXcQ';
    const id = 'youtube_$videoId';
    await container.read(youtubeMusicRepositoryProvider).saveTracks([
      const Track(
        id: id,
        youtubeVideoId: videoId,
        sourceId: 'source_youtube_music',
        title: 'Song',
        normalizedTitle: 'song',
      ),
    ]);
    final calls = <bool>[];
    var reject = false;
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'setSongLiked');
      expect(call.arguments['videoId'], videoId);
      expect(call.arguments['cookie'], 'SAPISID=fixture');
      calls.add(call.arguments['liked'] as bool);
      if (reject) throw PlatformException(code: 'network');
      return <String, Object>{};
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final favorites = container.read(favoriteRepositoryProvider);
    expect((await favorites.toggleFavorite(id)).dataOrNull, isTrue);
    expect(calls, isEmpty);
    await container
        .read(settingsRepositoryProvider)
        .setYouTubeMusicLikesEnabled(true);
    expect((await favorites.toggleFavorite(id)).dataOrNull, isFalse);
    expect((await favorites.setFavorite(id, true)).isSuccess, isTrue);
    reject = true;
    expect(
      (await favorites.setFavorite(id, false)).failureOrNull,
      isA<NetworkFailure>(),
    );
    expect(await favorites.watchIsFavorite(id).first, isTrue);
    expect(calls, [false, true, false]);
  });

  test(
    'community browse uses the restored session and shelf continuation',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      const client = YouTubeMusicClient(channel);
      final accounts = YouTubeMusicAccountRepository(
        InMemoryCredentialStore({
          'youtube_music_session':
              '{"name":"Listener","cookie":"SAPISID=fixture"}',
        }),
        client,
      );
      final repository = YouTubeMusicRepository(database, client, accounts);
      final account = (await accounts.restore())!;
      final arguments = <Map>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'getCommunityPlaylists');
        arguments.add(call.arguments as Map);
        return {
          'sections': [
            {
              'title': 'Trending community playlists',
              'collections': [
                {
                  'kind': 'playlists',
                  'title': 'Playlist',
                  'browseId': 'VLplaylist',
                },
                {
                  'kind': 'albums',
                  'title': 'An album',
                  'browseId': 'MPRE_album',
                },
              ],
            },
          ],
          if (arguments.length == 1) 'nextPage': 'shelf-token',
        };
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      final page = await repository.browseCommunityPlaylists(account, 'IN');
      expect(page.sections.single.collections, [playlist]);
      expect(page.nextPage, 'shelf-token');
      await repository.browseCommunityPlaylists(
        account,
        'IN',
        nextPage: page.nextPage,
      );
      expect(arguments, [
        {'cookie': 'SAPISID=fixture', 'region': 'IN'},
        {
          'cookie': 'SAPISID=fixture',
          'region': 'IN',
          'nextPage': 'shelf-token',
        },
      ]);
      await accounts.signOut();
      await expectLater(
        repository.browseCommunityPlaylists(account, 'IN'),
        throwsA(isA<AuthenticationFailure>()),
      );
      expect(arguments, hasLength(2));
    },
  );

  test(
    'saves locally and mirrors each type only when account sync is enabled',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(database),
          youtubeMusicAccountRepositoryProvider.overrideWithValue(
            YouTubeMusicAccountRepository(
              InMemoryCredentialStore({
                'youtube_music_session':
                    '{"name":"Listener","cookie":"SAPISID=fixture"}',
              }),
              const YouTubeMusicClient(channel),
            ),
          ),
          youtubeMusicClientProvider.overrideWithValue(
            const YouTubeMusicClient(channel),
          ),
        ],
      );
      addTearDown(container.dispose);
      final calls = <Map>[];
      var fail = false;
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'setCollectionInLibrary');
        calls.add(call.arguments as Map);
        if (fail) throw PlatformException(code: 'network');
        return <String, Object>{};
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      final action = container.read(updateYouTubeCollectionProvider);
      final repository = container.read(youtubeMusicRepositoryProvider);
      await action(album, saved: true, albumPlaylistId: playlistId);
      expect(calls, isEmpty);
      final localAlbums = await repository
          .watchSavedCollections(album.category)
          .first;
      expect(localAlbums.single.collection, album);
      final duplicate = (
        browseId: 'VL$playlistId',
        category: album.category,
        title: album.title,
        subtitle: album.subtitle,
        artworkUrl: album.artworkUrl,
      );
      expect(mergeSavedYouTubeCollections(localAlbums, [duplicate]), [album]);

      final settings = container.read(settingsRepositoryProvider);
      await settings.setYouTubeMusicHistoryEnabled(true);
      await action(album, saved: false, albumPlaylistId: playlistId);
      await action(artist, saved: true);
      fail = true;
      await expectLater(
        action(playlist, saved: true),
        throwsA(isA<NetworkFailure>()),
      );
      expect(
        await repository.watchSavedCollections(playlist.category).first,
        isEmpty,
      );
      fail = false;
      await action(playlist, saved: true);
      expect(calls, [
        {
          'kind': 'albums',
          'browseId': album.browseId,
          'albumPlaylistId': playlistId,
          'saved': false,
          'cookie': 'SAPISID=fixture',
        },
        {
          'kind': 'artists',
          'browseId': artist.browseId,
          'saved': true,
          'cookie': 'SAPISID=fixture',
        },
        for (var attempt = 0; attempt < 2; attempt++)
          {
            'kind': 'playlists',
            'browseId': playlist.browseId,
            'saved': true,
            'cookie': 'SAPISID=fixture',
          },
      ]);
      expect(
        await repository.watchSavedCollections(album.category).first,
        isEmpty,
      );
      expect(
        (await repository.watchSavedCollections(artist.category).first)
            .single
            .collection,
        artist,
      );
      expect(
        (await repository.watchSavedCollections(playlist.category).first)
            .single
            .collection,
        playlist,
      );
      await container.read(youtubeMusicAccountProvider.notifier).signOut();
      await action(album, saved: true, albumPlaylistId: playlistId);
      expect(calls, hasLength(4));
      expect(
        (await repository.watchSavedCollections(album.category).first)
            .single
            .collection,
        album,
      );
    },
  );
}
