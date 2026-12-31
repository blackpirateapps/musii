import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:musii/core/storage/secure_credential_store.dart';
import 'package:musii/features/jam/data/jam_chat.dart';
import 'package:musii/features/jam/data/jam_controller.dart';
import 'package:musii/features/jam/data/jam_transport.dart';
import 'package:musii/features/jam/domain/jam_protocol.dart';
import 'package:musii/features/library/domain/entities/music_entities.dart';
import 'package:musii/features/playback/data/repositories/playback_repository_impl.dart';
import 'package:musii/features/playback/domain/entities/playback_state.dart';
import 'package:musii/features/youtube_music/data/youtube_music_repository.dart';

class _Audio extends Mock implements MusiiAudioHandler {}

class _Catalog extends Mock implements YouTubeMusicRepository {}

class _Transport extends Mock implements JamTransport {}

void main() {
  test('temporary photo transport scopes HTTP requests and sends bounded binary data', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    final transport = JamTransport(
      Uri.parse('http://127.0.0.1:${server.port}'),
    );
    addTearDown(transport.dispose);
    final member = JamMembership.fromJson({
      'roomId': jamId(),
      'memberId': jamId(),
      'credential': 'B' * 43,
    });
    final object = jamId();
    const epoch = 'room-instance';
    final image = Uint8List.fromList(
      List.generate(140000, (byte) => byte % 256),
    );
    final order = <String>[];
    final progress = <double>[];
    server.listen((request) async {
      expect(
        request.headers.value(HttpHeaders.authorizationHeader),
        'Bearer ${member.credential}',
      );
      expect(request.headers.value('X-Jam-Instance'), epoch);
      expect(request.uri.query, isEmpty);
      expect(
        request.uri.path,
        startsWith('/api/v1/rooms/${member.roomId}/media'),
      );
      order.add(request.method);
      if (request.method == 'PUT') {
        expect(request.headers.contentType!.mimeType, 'image/webp');
        expect(request.contentLength, image.length);
        final bytes = await request.fold(
          BytesBuilder(),
          (all, chunk) => all..add(chunk),
        );
        expect(bytes.takeBytes(), image);
        request.response.write('{}');
      } else if (request.method == 'GET') {
        request.response.headers.contentType = ContentType('image', 'webp');
        request.response.headers.set(
          HttpHeaders.cacheControlHeader,
          'private, no-store',
        );
        request.response.add(image);
      } else {
        final json = jsonDecode(await utf8.decoder.bind(request).join());
        if (request.uri.path.endsWith('/finalize')) {
          expect(json, {'caption': 'A caption', 'replyTo': 5});
          request.response.write('{"sequence":6}');
        } else {
          expect(json, {'clientId': 'stable-id', 'bytes': image.length});
          request.response.write('{"id":"$object","state":"reserved"}');
        }
      }
      await request.response.close();
    });
    final response = await transport.media(
      'POST',
      '',
      member,
      epoch,
      data: {'clientId': 'stable-id', 'bytes': image.length},
    );
    expect((jsonDecode(utf8.decode(response.bytes)) as JamJson)['id'], object);
    await transport.media(
      'PUT',
      '/$object',
      member,
      epoch,
      photo: image,
      mime: 'image/webp',
      onProgress: progress.add,
    );
    final finalization = await transport.media(
      'POST',
      '/$object/finalize',
      member,
      epoch,
      data: {'caption': 'A caption', 'replyTo': 5},
    );
    expect(jsonDecode(utf8.decode(finalization.bytes)), {'sequence': 6});
    final downloaded = await transport.media(
      'GET',
      '/$object',
      member,
      epoch,
      length: image.length,
    );
    expect(downloaded.mime, 'image/webp');
    expect(downloaded.bytes, image);
    expect(progress, hasLength(3));
    expect(progress.last, 1);
    expect(order, ['POST', 'PUT', 'POST', 'GET']);
  });

  setUpAll(() => registerFallbackValue(<String>{}));

  test(
    'room creation seeds the playing song and eligible Up Next occurrences',
    () async {
      const youtube = Track(
        id: 'youtube_djV11Xbc914',
        sourceId: 'source_youtube_music',
        youtubeVideoId: 'djV11Xbc914',
        durationMs: 228000,
        title: 'Take On Me',
        normalizedTitle: 'take on me',
      );
      const drive = Track(
        id: 'drive-recording',
        sourceId: 'source_gdrive_music',
        driveFileId: 'drive-recording',
        durationMs: 140000,
        title: 'Local recording',
        normalizedTitle: 'local recording',
      );
      for (final track in <Track?>[null, drive, youtube]) {
        final audio = _Audio();
        final transport = _Transport();
        final reply = Completer<JamJson>();
        when(() => audio.currentSnapshot).thenReturn(
          PlayerStateSnapshot(
            currentTrack: track,
            isPlaying: track != null,
            queue: track == youtube
                ? [drive, youtube, youtube, drive, youtube]
                : [],
            queueIndex: track == youtube ? 1 : 0,
          ),
        );
        if (track != null) {
          when(() => audio.verifiedJamPosition(track))
              .thenReturn(const Duration(seconds: 12));
        }
        when(() => transport.post('', data: any(named: 'data')))
            .thenAnswer((_) => reply.future);
        final jam = JamController(
          transport: transport,
          storage: InMemoryCredentialStore(),
          audio: audio,
          catalog: _Catalog(),
        );
        try {
          final pending = jam.create('Listener');
          expect(await jam.create('Listener'), isFalse);
          reply.completeError(const JamApiError('INTERNAL_ERROR'));
          expect(await pending, isFalse);
          final data =
              verify(() => transport.post('', data: captureAny(named: 'data')))
                      .captured
                      .single
                  as JamJson;
          expect(data['displayName'], 'Listener');
          if (track == youtube) {
            expect(data['initialTrack']['videoId'], youtube.youtubeVideoId);
            expect(data['positionMs'], 12000);
            expect(data['initialPlaying'], isTrue);
            expect(data['initialQueue'], [
              JamEntry.trackPayload(youtube),
              JamEntry.trackPayload(youtube),
            ]);
          } else {
            expect(data.keys, ['displayName']);
          }
          expect(jam.joined, isFalse);
        } finally {
          jam.dispose();
        }
      }
    },
  );

  test(
    'a paginated 100-song playlist starts before its durations are ready',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      final roomId = jamId();
      final memberId = jamId();
      final snapshot = <String, dynamic>{
        'type': 'room_snapshot',
        'clockEpoch': 'clock',
        'revision': 1,
        'playbackRevision': 0,
        'collectionPlayback': true,
        'enqueueNext': true,
        'collectionQueueLimit': 200,
        'chatActivity': true,
        'queue': [],
        'members': [
          {
            'memberId': memberId,
            'displayName': 'Host',
            'role': 'host',
            'connected': true,
          },
        ],
      };
      final commands = <JamJson>[];
      final firstCommand = Completer<JamJson>();
      var finished = Completer<JamJson>();
      server.listen((request) async {
        switch (request.uri.path.split('/').last) {
          case 'join':
            await request.drain<void>();
            request.response.write(
              jsonEncode({
                'roomId': roomId,
                'memberId': memberId,
                'credential': 'A' * 43,
                'snapshot': snapshot,
              }),
            );
          case 'socket-ticket':
            await request.drain<void>();
            request.response.write(jsonEncode({'ticket': 'B' * 43}));
          case 'ws':
            final socket = await WebSocketTransformer.upgrade(
              request,
              protocolSelector: (_) => jamProtocol,
            );
            addTearDown(() async {
              await socket.close();
            });
            socket.add(jsonEncode(snapshot));
            socket.listen((event) {
              final command = jsonDecode(event as String) as JamJson;
              if (command['type'] != 'command') return;
              if (command['action'] == 'finishCollection') {
                finished.complete(command['data'] as JamJson);
                return;
              }
              commands.add(command);
              if (!firstCommand.isCompleted) firstCommand.complete(command);
              socket.add(
                jsonEncode({
                  'type': 'command_ack',
                  'commandId': command['commandId'],
                  'accepted': true,
                  'addedTracks': (command['data']['tracks'] as List).length,
                  'revision': 1,
                }),
              );
            });
            return;
        }
        await request.response.close();
      });
      final audio = _Audio();
      final catalog = _Catalog();
      final jam = JamController(
        transport: JamTransport(Uri.parse('http://127.0.0.1:${server.port}')),
        storage: InMemoryCredentialStore(),
        audio: audio,
        catalog: catalog,
      );
      addTearDown(jam.dispose);
      when(() => audio.currentSnapshot).thenReturn(const PlayerStateSnapshot());
      when(() => audio.beginJam(jam, createdRoom: null))
          .thenAnswer((_) async => false);
      when(() => audio.updateJamControls()).thenReturn(null);
      final durationGate = Completer<void>();
      when(() => catalog.resolveTrackDurationsMs(any()))
          .thenAnswer((invocation) async {
            await durationGate.future;
            final ids = invocation.positionalArguments.single as Set<String>;
            return {for (final id in ids) id: 180000};
          });
      final connected = Completer<void>();
      jam.addListener(() {
        if (jam.controlsPlayback && !connected.isCompleted) {
          connected.complete();
        }
      });
      expect(await jam.join('Host', JamInvite(roomId, 'C' * 43)), isTrue);
      await connected.future.timeout(const Duration(seconds: 3));

      final songs = List.generate(100, (index) {
        final id = 'video${index.toString().padLeft(6, '0')}';
        return Track(
          id: 'youtube_$id',
          sourceId: 'source_youtube_music',
          youtubeVideoId: id,
          title: 'Song $index',
          normalizedTitle: 'song $index',
          durationMs: index == 0 ? 180000 : 0,
        );
      });
      final playing = jam.playCollection(
        songs.take(50).toList(),
        loadMore: (_) async {
          expect(commands.first['action'], 'playCollection');
          return songs.skip(50).toList();
        },
      );
      final starter = await firstCommand.future.timeout(
        const Duration(seconds: 3),
      );
      expect(starter['action'], 'playCollection');
      expect(starter['data']['reportsCompletion'], isTrue);
      expect(starter['data']['tracks'], [JamEntry.trackPayload(songs.first)]);
      expect(commands, hasLength(1));
      expect(jam.catalogFeedback?.pending, isTrue);
      durationGate.complete();
      await playing.timeout(const Duration(seconds: 5));
      expect(await finished.future.timeout(const Duration(seconds: 3)), {
        'collectionId': starter['data']['collectionId'],
      });
      expect(commands.skip(1).map((item) => item['action']).toSet(), {
        'appendCollection',
      });
      expect(commands.map((item) => item['data']['collectionId']).toSet(), {
        starter['data']['collectionId'],
      });
      expect(
        commands.expand(
          (item) =>
              (item['data']['tracks'] as List).map((track) => track['videoId']),
        ),
        songs.map((song) => song.youtubeVideoId),
      );
      expect(jam.catalogFeedback?.text, 'Added 100 songs to Jam.');
      expect(jam.skippedCollectionSongs, isNull);

      commands.clear();
      finished = Completer<JamJson>();
      final queued = songs.take(30).toList();
      await jam.enqueueCollection(queued).timeout(const Duration(seconds: 5));
      expect(await finished.future.timeout(const Duration(seconds: 3)), {
        'collectionId': commands.first['data']['collectionId'],
      });
      expect(commands.first['action'], 'enqueueCollection');
      expect(commands.first.containsKey('expectedPlaybackRevision'), isFalse);
      expect(commands.skip(1).map((item) => item['action']).toSet(), {
        'appendCollection',
      });
      expect(
        commands.expand(
          (item) =>
              (item['data']['tracks'] as List).map((track) => track['videoId']),
        ),
        queued.map((song) => song.youtubeVideoId),
      );

      commands.clear();
      await jam
          .enqueueCollection(queued, next: true)
          .timeout(const Duration(seconds: 5));
      expect(commands.single['action'], 'enqueueNext');
      expect(commands.single['data']['collectionId'], isNull);
      expect(
        (commands.single['data']['tracks'] as List).map(
          (track) => track['videoId'],
        ),
        queued.map((song) => song.youtubeVideoId),
      );
    },
  );

  test(
    'guest reconnects with a bearer ticket and follows the playback setting',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      final origin = Uri.parse('http://127.0.0.1:${server.port}');
      final roomId = jamId();
      final host = jamId();
      final guest = jamId();
      final credential = List.filled(43, 'A').join();
      final invite = List.filled(43, 'B').join();
      final token = List.filled(43, 'C').join();
      final assignmentId = jamId();
      const initialVideo = 'dQw4w9WgXcQ';
      const initialEntry = 'host-song';
      const selection = Track(
        id: 'youtube_djV11Xbc914',
        sourceId: 'source_youtube_music',
        youtubeVideoId: 'djV11Xbc914',
        durationMs: 0,
        title: 'Take On Me',
        normalizedTitle: 'take on me',
      );
      final membership = <String, dynamic>{
        'roomId': roomId,
        'memberId': guest,
        'credential': credential,
      };
      final snapshot = <String, dynamic>{
        'type': 'room_snapshot',
        'roomId': roomId,
        'clockEpoch': 'clock',
        'revision': 1,
        'playbackRevision': 0,
        'chat': true,
        'chatTyping': true,
        'chatSongs': true,
        'chatSongMoments': true,
        'momentPlaybackOffsets': true,
        'songReactions': true,
        'songReactionState': {
          'roundId': 'initial-round',
          'entryId': initialEntry,
          'version': 0,
          'counts': <String, dynamic>{},
          'selected': null,
        },
        'collectionPlayback': true,
        'enqueueNext': true,
        'songTurn': null,
        'active': {
          'transitionId': 'host-start',
          'entryId': initialEntry,
          'videoId': initialVideo,
          'positionMs': 12000,
          'effectiveAtServerMs': DateTime.now().millisecondsSinceEpoch,
          'playing': true,
          'durationMs': 213000,
        },
        'pending': null,
        'currentTrack': {
          'entryId': initialEntry,
          'videoId': initialVideo,
          'title': 'Host song',
          'durationMs': 213000,
        },
        'queue': [],
        'members': [
          {
            'memberId': host,
            'displayName': 'Host',
            'role': 'host',
            'connected': true,
          },
          {
            'memberId': guest,
            'displayName': 'Guest',
            'role': 'guest',
            'connected': true,
          },
        ],
      };
      var ticketCount = 0;
      WebSocket? socket;
      final received = <JamJson>[];
      final enqueue = Completer<void>();
      final sharedTransport = Completer<void>();
      final moveReceived = Completer<void>();
      final pickReceived = Completer<JamJson>();
      final chatSent = Completer<JamJson>();
      final reactionSent = Completer<JamJson>();
      final chatCursors = <Object?>[];
      final typingFrames = <JamJson>[];
      final closingSockets = <WebSocket>{};
      Completer<JamJson>? heldPlay;
      var holdSelections = false;

      Future<void> disconnect(WebSocket connection) async {
        closingSockets.add(connection);
        await connection.close();
      }

      server.listen((request) async {
        final path = request.uri.path;
        switch (path.split('/').last) {
          case 'join':
            final data =
                jsonDecode(await utf8.decoder.bind(request).join()) as JamJson;
            expect(data, {'displayName': 'Guest', 'invite': invite});
            request.response.write(
              jsonEncode({...membership, 'snapshot': snapshot}),
            );
          case 'socket-ticket':
            expect(jsonDecode(await utf8.decoder.bind(request).join()), {
              'songTurn': true,
              'sleepTimer': true,
              'largeQueue': true,
              'songReactions': true,
              'musiiProfiles': true,
              'chatTyping': true,
              'chatImages': true,
              'chatSongs': true,
              'chatSongMoments': true,
              'momentPlaybackOffsets': true,
            });
            expect(
              request.headers.value(HttpHeaders.authorizationHeader),
              'Bearer $credential',
            );
            ticketCount++;
            request.response.write(jsonEncode({'ticket': token}));
          case 'ws':
            expect(
              request.headers.value(HttpHeaders.authorizationHeader),
              isNull,
            );
            final connection = await WebSocketTransformer.upgrade(
              request,
              protocolSelector: (protocols) {
                expect(protocols, [jamProtocol, 'ticket.$token']);
                return jamProtocol;
              },
            );
            addTearDown(() => disconnect(connection));
            socket = connection;
            connection.add(jsonEncode(snapshot));
            connection.listen((message) {
              // Clock probes can arrive after close starts on the old socket.
              if (closingSockets.contains(connection) ||
                  connection.readyState != WebSocket.open) {
                return;
              }
              final data = jsonDecode(message as String) as JamJson;
              if (data['type'] == 'clock_ping') {
                final now = DateTime.now().millisecondsSinceEpoch;
                connection.add(
                  jsonEncode({
                    'type': 'clock_pong',
                    'probeId': data['probeId'],
                    'clockEpoch': 'clock',
                    'serverReceivedAtMs': now,
                    'serverSentAtMs': now,
                  }),
                );
              } else if (data['type'] == 'chat_sync') {
                chatCursors.add(data['after']);
                final resumed = chatSent.isCompleted;
                if (resumed) {
                  unawaited(
                    chatSent.future.then((sent) {
                      final time = DateTime.now().millisecondsSinceEpoch;
                      connection.add(
                        jsonEncode({
                          'type': 'chat_replay',
                          'messages': [
                            {
                              'sequence': 1,
                              'senderId': guest,
                              'senderName': 'Guest',
                              'body': sent['body'],
                              'clientId': sent['clientId'],
                              'acceptedAt': time,
                            },
                            {
                              'sequence': 2,
                              'senderId': host,
                              'senderName': 'Host',
                              'body': 'While you were offline',
                              'kind': 'song',
                              'song': JamEntry.trackPayload(
                                selection,
                                durationMs: 228000,
                              ),
                              'clientId': 'peer',
                              'acceptedAt': time,
                            },
                          ],
                        }),
                      );
                      connection.add(
                        jsonEncode({
                          'type': 'chat_replay',
                          'complete': true,
                          'highWater': 2,
                        }),
                      );
                    }),
                  );
                } else {
                  connection.add(
                    jsonEncode({
                      'type': 'chat_replay',
                      'complete': true,
                      'highWater': 0,
                    }),
                  );
                  connection.add(
                    jsonEncode({
                      'type': 'chat_typing',
                      'memberId': host,
                      'active': true,
                    }),
                  );
                }
              } else if (data['type'] == 'chat_typing') {
                typingFrames.add(data);
              } else if (data['type'] == 'chat_send') {
                // The service commits this frame. The client misses the broadcast and ACK.
                chatSent.complete(data);
              } else if (data['type'] == 'song_react') {
                snapshot['songReactionState'] = {
                  ...snapshot['songReactionState'] as JamJson,
                  'version': 1,
                  'counts': {'fire': 1},
                  'selected': 'fire',
                };
                // Delivery is uncertain until the next authoritative snapshot.
                if (!reactionSent.isCompleted) reactionSent.complete(data);
              } else if (data['type'] == 'command') {
                received.add(data);
                if (!enqueue.isCompleted) enqueue.complete();
                if (data['action'] == 'playTrack' &&
                    !sharedTransport.isCompleted) {
                  sharedTransport.complete();
                }
                if (data['action'] == 'pickTurn' && !pickReceived.isCompleted) {
                  final track = data['data']['track'] as JamJson;
                  snapshot['revision'] = 3;
                  snapshot['songTurn'] = null;
                  snapshot['queue'] = [
                    {
                      ...track,
                      'entryId': 'picked-entry',
                      'addedBy': {'memberId': guest, 'displayName': 'Guest'},
                    },
                  ];
                  // Persist the pick, then drop the connection before its update and ACK.
                  pickReceived.complete(data);
                } else if (data['action'] == 'moveEntry') {
                  if (!moveReceived.isCompleted) moveReceived.complete();
                } else if (data['action'] == 'play' && heldPlay != null) {
                  heldPlay.complete(data);
                } else if (data['action'] == 'playTrack' && holdSelections) {
                  // Release an in-flight slot only after checking the waiting selection.
                } else if (data['action'] == 'enqueueCollection') {
                  connection.add(
                    jsonEncode({
                      'type': 'command_ack',
                      'commandId': data['commandId'],
                      'accepted': true,
                      'revision': snapshot['revision'],
                      'addedTracks': 1,
                    }),
                  );
                } else {
                  connection.add(
                    jsonEncode({
                      'type': 'command_ack',
                      'commandId': data['commandId'],
                      'accepted': true,
                    }),
                  );
                }
              }
            });
            return;
          case 'leave':
            expect(
              request.headers.value(HttpHeaders.authorizationHeader),
              'Bearer $credential',
            );
            request.response.write('{"left":true}');
          default:
            request.response.statusCode = 404;
        }
        await request.response.close();
      });

      final store = InMemoryCredentialStore();
      final audio = _Audio();
      final catalog = _Catalog();
      when(() => catalog.resolveTrackDurationMs('djV11Xbc914'))
          .thenAnswer((_) async => 228000);
      when(() => catalog.resolveTrackDurationsMs(any()))
          .thenAnswer((_) async => {});
      when(() => audio.currentSnapshot).thenReturn(
        const PlayerStateSnapshot(
          currentTrack: selection,
          queue: [selection, selection],
          isPlaying: true,
        ),
      );
      final jam = JamController(
        transport: JamTransport(origin),
        storage: store,
        audio: audio,
        catalog: catalog,
      );
      addTearDown(jam.dispose);
      when(() => audio.beginJam(jam, createdRoom: null))
          .thenAnswer((_) async => false);
      when(() => audio.endJam(jam)).thenAnswer((_) async {});
      when(() => audio.updateJamControls()).thenReturn(null);
      when(() => audio.jamReady).thenReturn(false);
      when(() => audio.jamLoaded).thenReturn(true);
      when(() => audio.jamPosition).thenReturn(Duration.zero);
      when(() => audio.jamDuration).thenReturn(const Duration(seconds: 213));
      when(() => catalog.savedTrackArtwork('youtube_$initialVideo'))
          .thenAnswer((_) async => null);
      when(() => catalog.saveTracks(any(), preserveExisting: true))
          .thenAnswer((_) async {});
      registerFallbackValue(selection);
      when(() => audio.cacheUpcomingJamTrack(jam, any()))
          .thenAnswer((_) async {});
      registerFallbackValue(Duration.zero);
      registerFallbackValue(() => true);
      Track? joinedTrack;
      final retryPosition = Completer<Duration>();
      final completeRetry = Completer<void>();
      when(
        () => audio.prepareJamTrack(
          jam,
          initialEntry,
          any(),
          position: any(named: 'position'),
          stillCurrent: any(named: 'stillCurrent'),
        ),
      ).thenAnswer((call) async {
        joinedTrack = call.positionalArguments[2] as Track;
        if (audio.currentSnapshot.hasLoadError) {
          retryPosition.complete(call.namedArguments[#position] as Duration);
          await completeRetry.future;
          when(() => audio.currentSnapshot)
              .thenReturn(PlayerStateSnapshot(currentTrack: joinedTrack));
        }
      });
      final joinedPlayback = Completer<Duration>();
      final retriedPlayback = Completer<Duration>();
      when(
        () => audio.followJam(
          jam,
          initialEntry,
          position: any(named: 'position'),
          seek: any(named: 'seek'),
          playing: true,
          replay: any(named: 'replay'),
          stillCurrent: any(named: 'stillCurrent'),
        ),
      ).thenAnswer((call) async {
        final position = call.namedArguments[#position] as Duration;
        if (!joinedPlayback.isCompleted) {
          joinedPlayback.complete(position);
        } else if (completeRetry.isCompleted && !retriedPlayback.isCompleted) {
          retriedPlayback.complete(position);
        }
      });
      when(() => audio.prefetchJamTrack('djV11Xbc914')).thenAnswer(
        (_) async => (
          uri: Uri.parse('https://example.test/song'),
          format: null,
          bitrate: null,
          sampleRate: null,
          channels: null,
          fileSize: null,
        ),
      );

      Future<void> connected() async {
        for (var i = 0; i < 150; i++) {
          if (jam.connection == JamConnection.connected) return;
          await Future<void>.delayed(const Duration(milliseconds: 15));
        }
        fail('Timed out waiting for a Jam snapshot');
      }

      Future<void> chatReady() async {
        for (var i = 0; i < 150; i++) {
          if (jam.chat.state == JamChatState.ready) return;
          await Future<void>.delayed(const Duration(milliseconds: 15));
        }
        fail('Timed out waiting for chat replay');
      }

      expect(await jam.join('Guest', JamInvite(roomId, invite)), isTrue);
      await connected();
      verify(() => audio.beginJam(jam, createdRoom: null)).called(1);
      expect(
        await joinedPlayback.future.timeout(const Duration(seconds: 3)),
        greaterThanOrEqualTo(const Duration(seconds: 12)),
      );
      expect(joinedTrack?.youtubeVideoId, initialVideo);
      expect(received, isEmpty);
      expect(jam.host, isFalse);
      expect(jam.controlsPlayback, isFalse);

      // A guest can reload the same occurrence without room transport rights.
      await Future<void>.delayed(Duration.zero);
      when(() => audio.currentSnapshot).thenReturn(
        PlayerStateSnapshot(currentTrack: joinedTrack, hasLoadError: true),
      );
      jam.playbackFailed();
      expect(jam.canRetryLocalPlayback, isTrue);
      jam.intent(JamAction.play);
      final retryAt = await retryPosition.future.timeout(
        const Duration(seconds: 3),
        onTimeout: () => fail('Play did not reload the failed guest audio'),
      );
      expect(retryAt, greaterThanOrEqualTo(const Duration(seconds: 12)));
      jam.intent(JamAction.play);
      completeRetry.complete();
      expect(
        await retriedPlayback.future.timeout(
          const Duration(seconds: 3),
          onTimeout: () => fail('Reloaded guest audio did not resume'),
        ),
        greaterThanOrEqualTo(const Duration(seconds: 12)),
      );
      verify(
        () => audio.prepareJamTrack(
          jam,
          initialEntry,
          any(),
          position: any(named: 'position'),
          stillCurrent: any(named: 'stillCurrent'),
        ),
      ).called(2);
      expect(jam.localPlaybackEntryId, initialEntry);
      expect(jam.canRetryLocalPlayback, isFalse);
      expect(jam.playerMessage, isNull);
      expect(received, isEmpty);

      final reactionChanges = <Object?>[];
      final reactionSubscription = jam.reactions.changes.listen(
        reactionChanges.add,
      );
      addTearDown(reactionSubscription.cancel);
      expect(jam.reactions.enabled, isTrue);
      jam.reactions.toggle(JamReaction.fire);
      expect(jam.reactions.selected, JamReaction.fire);
      final sentReaction = await reactionSent.future.timeout(
        const Duration(seconds: 3),
      );
      expect(sentReaction.remove('commandId'), isA<String>());
      expect(sentReaction, {
        'type': 'song_react',
        'entryId': initialEntry,
        'roundId': 'initial-round',
        'expectedVersion': 0,
        'reaction': 'fire',
      });
      expect(received, isEmpty);
      await chatReady();
      expect(jam.chat.supportsMoments, isTrue);
      expect(jam.snapshot?.supportsMomentPlaybackOffsets, isTrue);
      for (var i = 0; i < 150 && jam.chat.typingMembers.value.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 15));
      }
      expect(jam.chat.typingMembers.value, [host]);
      expect(jam.chat.unread, isFalse);
      jam.chat.setDraft('  <b>hello</b> 🎵  ');
      expect(jam.chat.submit(), isTrue);
      expect(
        (await chatSent.future.timeout(const Duration(seconds: 3)))['body'],
        '<b>hello</b> 🎵',
      );
      expect(typingFrames, [
        {'type': 'chat_typing', 'active': true},
        {'type': 'chat_typing', 'active': false},
      ]);
      expect(
        await jam.roomCommand(
          JamAction.removeEntry,
          data: {'entryId': 'queued'},
        ),
        'HOST_ONLY',
      );
      jam.intent(JamAction.seek, position: const Duration(seconds: 10));
      jam.intent(JamAction.next);
      jam.intent(JamAction.playTrack, track: selection);
      jam.intent(JamAction.enqueue, track: selection);
      expect(jam.catalogFeedback?.pending, isTrue);
      await enqueue.future.timeout(const Duration(seconds: 3));
      expect(received.map((message) => message['action']), ['enqueue']);
      expect(received.first['data']['durationMs'], 228000);
      snapshot['guestControls'] = true;
      snapshot['revision'] = 2;
      snapshot['songTurn'] = {'assignmentId': assignmentId, 'memberId': guest};
      socket!.add(jsonEncode(snapshot));
      for (var i = 0; i < 150 && !jam.controlsPlayback; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 15));
      }
      expect(jam.controlsPlayback, isTrue);
      expect(jam.claimTurnPrompt(assignmentId), isTrue);
      expect(jam.claimTurnPrompt(assignmentId), isFalse);
      jam.intent(JamAction.play);
      jam.intent(JamAction.pause);
      jam.intent(JamAction.seek, position: const Duration(seconds: 10));
      jam.intent(JamAction.next);
      jam.intent(JamAction.playTrack, track: selection);
      await sharedTransport.future.timeout(const Duration(seconds: 3));
      expect(received.map((message) => message['action']), [
        'enqueue',
        'play',
        'pause',
        'seek',
        'next',
        'playTrack',
      ]);
      expect(received.last['data'], received.first['data']);
      expect(received.last['expectedPlaybackRevision'], 0);
      expect(await store.read('musii.jam.membership.v1'), contains(credential));
      expect(
        jsonDecode(
          (await store.read('musii.jam.membership.v1'))!,
        )['presentedSongTurn'],
        assignmentId,
      );
      expect(
        await jam.roomCommand(JamAction.playNext, data: {'entryId': 'queued'}),
        isNull,
      );
      expect(received.last['action'], 'playNext');
      expect(received.last['data'], {'entryId': 'queued'});
      expect(received.last, isNot(contains('expectedPlaybackRevision')));
      final move = jam.roomCommand(
        JamAction.moveEntry,
        data: {
          'entryId': 'queued',
          'neighborId': 'neighbor',
          'placement': 'before',
        },
      );
      await moveReceived.future.timeout(const Duration(seconds: 3));
      expect(await jam.roomCommand(JamAction.previous), 'COMMAND_PENDING');
      final pick = jam.songTurnCommand(
        JamAction.pickTurn,
        assignmentId: assignmentId,
        track: selection,
      );
      final firstAttempt = await pickReceived.future.timeout(
        const Duration(seconds: 3),
      );
      expect(firstAttempt, isNot(contains('expectedPlaybackRevision')));
      expect(firstAttempt['data']['assignmentId'], assignmentId);
      expect(firstAttempt['data']['track'], received.first['data']);
      unawaited(disconnect(socket!));
      expect(await move, 'RECONNECTING');
      for (var i = 0; i < 150 && ticketCount < 2; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 15));
      }
      await connected();
      await chatReady();
      expect(ticketCount, 2);
      expect(jam.reactions.enabled, isTrue);
      expect(jam.reactions.selected, JamReaction.fire);
      expect(jam.reactions.count(JamReaction.fire), 1);
      expect(reactionChanges.whereType<Object>(), isEmpty);
      expect(chatCursors, [null, 0]);
      expect(jam.chat.typingMembers.value, isEmpty);
      expect(jam.chat.pending, isNull);
      expect(jam.chat.messageCount, 2);
      expect(jam.chat.isOwn(jam.chat.messageAt(0)), isTrue);
      expect(jam.chat.unread, isTrue);
      expect(jam.chat.unreadCount, 1);
      expect(jam.chat.latestMessage?.body, 'While you were offline');
      final shared = jam.chat.latestMessage!.song!;
      expect(shared.youtubeVideoId, selection.youtubeVideoId);
      expect(await jam.playChatSong(shared, next: true), isNull);
      expect(received.last['action'], 'enqueueNext');
      expect(received.last['data'], {
        'tracks': [JamEntry.trackPayload(shared)],
      });
      expect(await jam.playChatSong(shared, next: false), isNull);
      expect(received.last['action'], 'playTrack');
      expect(received.last['data'], JamEntry.trackPayload(shared));
      expect(received.last['expectedPlaybackRevision'], 0);
      expect(jam.myTurn, isNull);
      expect(jam.snapshot?.queue.single.credits, ['Added by Guest']);
      expect(await pick.timeout(const Duration(seconds: 8)), isNull);
      expect(received.where((message) => message['action'] == 'pickTurn'), [
        firstAttempt,
        firstAttempt,
      ]);
      expect(
        received.where((message) => message['action'] == 'moveEntry'),
        hasLength(1),
      );

      final artwork = File('${Directory.systemTemp.path}/${jamId()}.jpg');
      await artwork.create();
      addTearDown(artwork.delete);
      when(() => catalog.savedTrackArtwork(selection.id)).thenAnswer(
        (_) async => (
          artworkPath: artwork.path,
          artworkUrl: null,
          albumName: 'Hunting High and Low',
        ),
      );
      final prepared = <Track>[];
      when(
        () => audio.prepareJamTrack(
          jam,
          any(),
          any(),
          position: any(named: 'position'),
          stillCurrent: any(named: 'stillCurrent'),
        ),
      ).thenAnswer((call) async {
        prepared.add(call.positionalArguments[2] as Track);
        if (audio.currentSnapshot.hasLoadError) {
          when(() => audio.currentSnapshot)
              .thenReturn(PlayerStateSnapshot(currentTrack: prepared.last));
        }
      });
      when(() => audio.jamLoaded).thenReturn(false);

      final entry = (snapshot['queue'] as List).single as JamJson;
      snapshot['queue'] = [];
      for (final hasLocalArtwork in [true, false]) {
        final videoId = hasLocalArtwork
            ? selection.youtubeVideoId!
            : 'abcdefghijk';
        if (!hasLocalArtwork) {
          when(() => catalog.savedTrackArtwork('youtube_$videoId'))
              .thenAnswer((_) async => null);
        }
        final entryId = jamId();
        snapshot['revision'] = (snapshot['revision'] as int) + 1;
        snapshot['currentTrack'] = {
          ...entry,
          'entryId': entryId,
          'videoId': videoId,
        };
        snapshot['active'] = {
          'transitionId': jamId(),
          'entryId': entryId,
          'videoId': videoId,
          'positionMs': 0,
          'effectiveAtServerMs': DateTime.now().millisecondsSinceEpoch,
          'playing': false,
          'durationMs': 228000,
        };
        socket!.add(jsonEncode(snapshot));
        final expectedCount = hasLocalArtwork ? 1 : 2;
        for (var i = 0; i < 150 && prepared.length < expectedCount; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 15));
        }
        expect(prepared, hasLength(expectedCount));
        expect(
          prepared.last.artworkPath,
          hasLocalArtwork ? artwork.path : null,
        );
        expect(
          prepared.last.artworkUrl,
          'https://i.ytimg.com/vi/$videoId/mqdefault.jpg',
        );
        if (hasLocalArtwork) {
          expect(prepared.last.albumName, 'Hunting High and Low');
        }
      }

      final resumed = Completer<void>();
      when(() => audio.jamLoaded).thenReturn(true);
      when(() => audio.jamReady).thenReturn(false);
      when(() => audio.jamPosition).thenReturn(Duration.zero);
      when(
        () => audio.followJam(
          jam,
          any(),
          position: any(named: 'position'),
          seek: any(named: 'seek'),
          playing: any(named: 'playing'),
          replay: any(named: 'replay'),
          stillCurrent: any(named: 'stillCurrent'),
        ),
      ).thenAnswer((call) async {
        if (call.namedArguments[#playing] == true && !resumed.isCompleted) {
          resumed.complete();
        }
      });
      final play = heldPlay = Completer<JamJson>();
      final beforePlay = received.length;
      // A paused room still needs its shared Play command before local audio
      // can resume. The new playing anchor reloads the failed source.
      when(() => audio.currentSnapshot).thenReturn(
        PlayerStateSnapshot(currentTrack: prepared.last, hasLoadError: true),
      );
      jam.playbackFailed();
      jam.intent(JamAction.play);
      jam.intent(JamAction.play);
      expect(await jam.roomCommand(JamAction.play), 'COMMAND_PENDING');
      expect(jam.transportFeedback, (
        text: 'Starting Jam playback…',
        pending: true,
      ));
      final command = await play.future.timeout(const Duration(seconds: 3));
      final revision = (snapshot['revision'] as int) + 1;
      snapshot['revision'] = revision;
      snapshot['pending'] = {
        ...(snapshot['active'] as JamJson),
        'transitionId': jamId(),
        'effectiveAtServerMs': DateTime.now().millisecondsSinceEpoch + 450,
        'playing': true,
      };
      socket!.add(jsonEncode(snapshot));
      socket!.add(
        jsonEncode({
          'type': 'command_ack',
          'commandId': command['commandId'],
          'accepted': true,
          'revision': revision,
        }),
      );
      for (var i = 0; i < 150 && jam.snapshot?.revision != revision; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 15));
      }
      expect(jam.snapshot?.revision, revision);
      expect(jam.playbackPending(JamAction.play), isTrue);
      jam.intent(JamAction.play);
      await resumed.future.timeout(
        const Duration(seconds: 3),
        onTimeout: () => fail('The playing room did not resume local audio'),
      );
      expect(prepared, hasLength(3));
      expect(prepared[1].id, prepared[2].id);
      for (var i = 0; i < 150 && jam.playbackPending(JamAction.play); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 15));
      }
      expect(jam.playbackPending(JamAction.play), isFalse);
      expect(jam.transportFeedback, isNull);
      expect(received.skip(beforePlay).map((command) => command['action']), [
        'play',
      ]);

      final rejectedPlay = heldPlay = Completer<JamJson>();
      jam.intent(JamAction.play);
      final rejected = await rejectedPlay.future.timeout(
        const Duration(seconds: 3),
      );
      socket!.add(
        jsonEncode({
          'type': 'command_ack',
          'commandId': rejected['commandId'],
          'accepted': false,
          'code': 'STALE_PLAYBACK',
        }),
      );
      for (var i = 0; i < 150 && jam.playbackPending(JamAction.play); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 15));
      }
      expect(jam.transportFeedback, (
        text: 'Room playback changed. Try again.',
        pending: false,
      ));

      snapshot['guestControls'] = false;
      snapshot['revision'] = (snapshot['revision'] as int) + 1;
      socket!.add(jsonEncode(snapshot));
      for (var i = 0; i < 150 && jam.controlsPlayback; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 15));
      }
      expect(jam.controlsPlayback, isFalse);
      await jam.playCollection([
        selection,
        selection.copyWith(
          title: 'Unavailable song',
          youtubeVideoId: 'invalid',
        ),
        selection.copyWith(title: 'A later occurrence'),
      ]);
      for (var i = 0; i < 150 && jam.catalogFeedback?.pending == true; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 15));
      }
      expect(received.last['action'], 'enqueueCollection');
      expect(received.last, isNot(contains('expectedPlaybackRevision')));
      expect(
        (received.last['data']['tracks'] as List).map(
          (track) => track['title'],
        ),
        [selection.title, 'A later occurrence'],
      );
      expect(
        jam.catalogFeedback?.text,
        'Added 1 of 3 songs to Jam. 2 skipped. The Jam queue is full.',
      );
      expect(jam.skippedCollectionSongs, [
        'Unavailable song',
        'A later occurrence',
      ]);
      snapshot['guestControls'] = true;
      snapshot['revision'] = (snapshot['revision'] as int) + 1;
      socket!.add(jsonEncode(snapshot));
      for (var i = 0; i < 150 && !jam.controlsPlayback; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 15));
      }
      expect(jam.controlsPlayback, isTrue);

      final queued = List.generate(
        7,
        (index) => <String, dynamic>{
          'entryId': 'preload-$index',
          'videoId': 'jamCACHE00$index',
          'title': 'Upcoming song $index',
          'durationMs': 228000,
        },
      );
      void updateQueue(List<JamJson> queue) {
        snapshot['queue'] = queue;
        snapshot['revision'] = (snapshot['revision'] as int) + 1;
        socket!.add(jsonEncode(snapshot));
      }

      final cacheRequests = <String>[];
      final firstFive = Completer<void>();
      final newHeadStarted = Completer<void>();
      final releaseNewHead = Completer<void>();
      when(() => audio.cacheUpcomingJamTrack(jam, any())).thenAnswer((
        call,
      ) async {
        final videoId = (call.positionalArguments[1] as Track).youtubeVideoId!;
        cacheRequests.add(videoId);
        if (cacheRequests.length == 5) firstFive.complete();
        if (videoId == queued.last['videoId']) {
          newHeadStarted.complete();
          await releaseNewHead.future;
        }
      });
      updateQueue([
        queued.first,
        {...queued.first, 'entryId': 'duplicate'},
        ...queued.skip(1),
      ]);
      await firstFive.future.timeout(const Duration(seconds: 3));
      expect(cacheRequests, queued.take(5).map((entry) => entry['videoId']));

      updateQueue(queued.reversed.toList());
      await newHeadStarted.future.timeout(const Duration(seconds: 3));
      updateQueue([]);
      for (var i = 0; i < 150 && jam.snapshot!.queue.isNotEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 15));
      }
      expect(jam.snapshot!.queue, isEmpty);
      releaseNewHead.complete();
      await Future<void>.delayed(Duration.zero);
      expect(cacheRequests, [
        ...queued.take(5).map((entry) => entry['videoId']),
        queued.last['videoId'],
      ]);

      holdSelections = true;
      final beforeBurst = received.length;
      for (var i = 1; i <= 40; i++) {
        jam.intent(
          JamAction.playTrack,
          track: selection.copyWith(
            youtubeVideoId: 'burst${i.toString().padLeft(6, '0')}',
            title: 'Song $i',
            durationMs: 228000,
          ),
        );
      }
      expect(jam.catalogFeedback, (
        text: 'Waiting for the Jam to confirm earlier selections…',
        pending: true,
      ));
      for (var i = 0; i < 150 && received.length < beforeBurst + 32; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 15));
      }
      expect(received.length, beforeBurst + 32);
      expect(received.last['data']['title'], 'Song 32');
      socket!.add(
        jsonEncode({
          'type': 'command_ack',
          'commandId': received[beforeBurst]['commandId'],
          'accepted': true,
        }),
      );
      for (var i = 0; i < 150 && received.length < beforeBurst + 33; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 15));
      }
      expect(received.length, beforeBurst + 33);
      expect(received.last['data']['title'], 'Song 40');
      expect(await jam.leave(), isTrue);
      expect(jam.chat.messageCount, 0);
      expect(jam.chat.unread, isFalse);
      expect(jam.chat.latestMessage, isNull);
      expect(await store.read('musii.jam.membership.v1'), isNull);
      verify(() => audio.endJam(jam)).called(1);
    },
  );
}
