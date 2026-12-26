import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
// ignore: depend_on_referenced_packages
import 'package:just_audio_platform_interface/just_audio_platform_interface.dart';
import 'package:radiozeit/features/player/media_player.dart';

/// Stands in for the native player. Like the real one, play() stays pending
/// until playback pauses or ends.
class FakePlayer extends AudioPlayerPlatform {
  FakePlayer(super.id);

  final events = StreamController<PlaybackEventMessage>.broadcast();
  final loads = <LoadRequest>[];
  Completer<void>? _playing;
  bool get isPlaying => _playing != null;

  void emit(ProcessingStateMessage state, {int index = 0, int sec = 0}) =>
      events.add(PlaybackEventMessage(
        processingState: state,
        updateTime: DateTime.now(),
        updatePosition: Duration(seconds: sec),
        bufferedPosition: Duration(seconds: sec),
        duration: const Duration(seconds: 60),
        icyMetadata: null,
        currentIndex: index,
        androidAudioSessionId: null,
      ));

  /// What the Android plugin does when a segment can't be loaded: report the
  /// error, then move to the next segment by itself.
  void failAndSkip({required int toIndex}) {
    events.addError(PlatformException(code: '0', message: 'Source error'));
    emit(ProcessingStateMessage.ready, index: toIndex);
  }

  void _endPlay() {
    _playing?.complete();
    _playing = null;
  }

  @override
  Stream<PlaybackEventMessage> get playbackEventMessageStream => events.stream;

  @override
  Future<LoadResponse> load(LoadRequest request) async {
    loads.add(request);
    emit(ProcessingStateMessage.ready,
        index: request.initialIndex ?? 0,
        sec: request.initialPosition?.inSeconds ?? 0);
    return LoadResponse(duration: const Duration(seconds: 60));
  }

  @override
  Future<PlayResponse> play(PlayRequest request) async {
    await (_playing ??= Completer<void>()).future;
    return PlayResponse();
  }

  @override
  Future<PauseResponse> pause(PauseRequest request) async {
    _endPlay();
    return PauseResponse();
  }

  @override
  Future<SeekResponse> seek(SeekRequest request) async => SeekResponse();
  @override
  Future<SetVolumeResponse> setVolume(SetVolumeRequest r) async =>
      SetVolumeResponse();
  @override
  Future<SetSpeedResponse> setSpeed(SetSpeedRequest r) async =>
      SetSpeedResponse();
  @override
  Future<SetPitchResponse> setPitch(SetPitchRequest r) async =>
      SetPitchResponse();
  @override
  Future<SetSkipSilenceResponse> setSkipSilence(
          SetSkipSilenceRequest r) async =>
      SetSkipSilenceResponse();
  @override
  Future<SetLoopModeResponse> setLoopMode(SetLoopModeRequest r) async =>
      SetLoopModeResponse();
  @override
  Future<SetShuffleModeResponse> setShuffleMode(
          SetShuffleModeRequest r) async =>
      SetShuffleModeResponse();
  @override
  Future<SetAndroidAudioAttributesResponse> setAndroidAudioAttributes(
          SetAndroidAudioAttributesRequest r) async =>
      SetAndroidAudioAttributesResponse();
}

class FakeJustAudio extends JustAudioPlatform {
  final players = <FakePlayer>[];

  @override
  Future<AudioPlayerPlatform> init(InitRequest request) async {
    players.add(FakePlayer(request.id));
    return players.last;
  }

  @override
  Future<DisposePlayerResponse> disposePlayer(
      DisposePlayerRequest request) async {
    for (final p in players.where((p) => p.id == request.id)) {
      p._endPlay();
    }
    return DisposePlayerResponse();
  }
}

Future<void> settle([int ms = 100]) =>
    Future<void>.delayed(Duration(milliseconds: ms));

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  late FakeJustAudio audio;
  late MediaPlayer player;
  late Set<String> missing;

  FakePlayer native() => audio.players.last;
  PlaybackState state() => player.playbackState.value;

  setUp(() {
    for (final name in [
      'com.ryanheise.audio_session',
      'com.ryanheise.android_audio_manager',
      'com.ryanheise.av_audio_session',
      'dev.fluttercommunity.plus/connectivity',
      'dev.fluttercommunity.plus/connectivity_status',
    ]) {
      binding.defaultBinaryMessenger
          .setMockMethodCallHandler(MethodChannel(name), (_) async => null);
    }
    missing = {};
    JustAudioPlatform.instance = audio = FakeJustAudio();
  });

  tearDown(() => player.destroy());

  Future<void> run(Future<void> Function() body) => http.runWithClient(
        () {
          // Created in here so that its timers use the mock client too.
          player = MediaPlayer();
          return body();
        },
        () => MockClient((request) async {
          final path = request.url.path;
          if (path.endsWith('.m3u8')) {
            return http.Response(
                [
                  '#EXTM3U',
                  for (var i = 0; i < 5; i++) ...[
                    '#EXTINF:60.0,',
                    'https://x.test/$i.m4a',
                  ],
                ].join('\n'),
                200);
          }
          return http.Response('', missing.contains(path) ? 404 : 200);
        }),
      );

  Future<void> startArchive() async {
    await player.playArchiveHls(
      url: 'https://x.test/playlist.m3u8',
      headers: {},
      item: const MediaItem(id: 'archive:1', title: 'Show'),
    );
    await settle();
  }

  test('resuming reports playing at once, not when playback ends', () async {
    await run(() async {
      await startArchive();
      expect(state().playing, isTrue);

      await player.pause();
      await settle();
      expect(state().playing, isFalse);

      unawaited(Future<void>.value(player.resume()));
      await settle();
      expect(native().isPlaying, isTrue);
      expect(state().playing, isTrue);
    });
  });

  test('a segment that fails to load is retried in place, not skipped',
      () async {
    await run(() async {
      await startArchive();
      native().emit(ProcessingStateMessage.ready, index: 1, sec: 20);
      await settle();
      native().failAndSkip(toIndex: 2);
      await settle();

      // Holds the position, and stays in the foreground while retrying.
      expect(player.position.value, closeTo(80, 1));
      expect(state().playing, isTrue);
      expect(state().processingState, AudioProcessingState.buffering);

      await settle(1300);
      final load = native().loads.single;
      expect(load.initialIndex, 1);
      expect(load.initialPosition!.inMilliseconds / 1000, closeTo(20, 1));
      expect(native().isPlaying, isTrue);
      expect(player.position.value, closeTo(80, 1));
    });
  });

  test('a segment that no longer exists is skipped', () async {
    missing = {'/2.m4a'};
    await run(() async {
      await startArchive();
      native().emit(ProcessingStateMessage.buffering, index: 1, sec: 60);
      await settle();
      native().failAndSkip(toIndex: 2);
      await settle(1300);

      expect(native().loads.single.initialIndex, 3);
      expect(native().isPlaying, isTrue);
    });
  });

  test('pausing during a retry holds until resumed', () async {
    await run(() async {
      await startArchive();
      native().emit(ProcessingStateMessage.ready, index: 1, sec: 20);
      await settle();
      native().failAndSkip(toIndex: 2);
      await settle();
      await player.pause();
      final players = audio.players.length;
      await settle(1300);
      expect(audio.players.length, players);
      expect(player.isLoading.value, isFalse);

      await player.resume();
      await settle();
      expect(native().loads.single.initialIndex, 1);
      expect(native().isPlaying, isTrue);
    });
  });

  test('stopping during a retry cancels it', () async {
    await run(() async {
      await startArchive();
      native().failAndSkip(toIndex: 1);
      await settle();
      await player.stop();
      final players = audio.players.length;
      await settle(1300);
      expect(audio.players.length, players);
      expect(state().playing, isFalse);
    });
  });

  test('the player is stopped when an archive ends', () async {
    await run(() async {
      await startArchive();
      native().emit(ProcessingStateMessage.completed, index: 4, sec: 60);
      await settle();
      expect(player.isStopped(), isTrue);
      expect(player.isPlaying.value, isFalse);
      expect(state().playing, isFalse);
    });
  });
}
