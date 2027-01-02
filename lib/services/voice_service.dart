import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../core/network/api_exception.dart';

/// Result returned when a voice recording finishes successfully.
class VoiceRecording {
  const VoiceRecording({
    required this.path,
    required this.durationSeconds,
  });

  final String path;
  final int durationSeconds;
}

/// Snapshot emitted on [VoiceService.playbackStream] during audio playback.
class VoicePlaybackState {
  const VoicePlaybackState({
    required this.isPlaying,
    required this.position,
    required this.duration,
    this.completed = false,
  });

  const VoicePlaybackState.idle()
      : isPlaying = false,
        position = Duration.zero,
        duration = Duration.zero,
        completed = false;

  final bool isPlaying;
  final Duration position;
  final Duration duration;
  final bool completed;

  VoicePlaybackState copyWith({
    bool? isPlaying,
    Duration? position,
    Duration? duration,
    bool? completed,
  }) {
    return VoicePlaybackState(
      isPlaying: isPlaying ?? this.isPlaying,
      position: position ?? this.position,
      duration: duration ?? this.duration,
      completed: completed ?? this.completed,
    );
  }
}

/// Abstract audio recording and playback contract for Chat voice messages.
///
/// Production code uses [DeviceVoiceService] (`record` + `audioplayers` +
/// `path_provider`); unit and widget tests inject [FakeVoiceService] so they
/// run deterministically with zero platform channels.
abstract class VoiceService {
  /// Returns `true` if microphone permission is granted (or can be granted).
  Future<bool> hasPermission();

  /// Starts recording audio to a temporary file.
  Future<void> startRecording();

  /// Stops the active recording and returns its file path and duration in
  /// seconds, or `null` if no recording was active.
  Future<VoiceRecording?> stopRecording();

  /// Stops the active recording and deletes any temporary audio file.
  Future<void> cancelRecording();

  /// Plays an audio clip from [path] (a bundled asset path when [isAsset] is
  /// `true`, or a local file path otherwise).
  Future<void> play(String path, {bool isAsset = false});

  /// Pauses active audio playback.
  Future<void> pause();

  /// Stops active audio playback and resets position to zero.
  Future<void> stopPlayback();

  /// Seeks active audio playback to [position].
  Future<void> seek(Duration position);

  /// Broadcast stream of playback state, position, duration, and completion.
  Stream<VoicePlaybackState> get playbackStream;

  /// Releases underlying recorder, player, and stream resources.
  Future<void> dispose();
}

/// Real device implementation of [VoiceService] backed by `record` (AAC/m4a in
/// `getTemporaryDirectory()`), `audioplayers` (`DeviceFileSource` /
/// `AssetSource`), and `path_provider`.
class DeviceVoiceService implements VoiceService {
  DeviceVoiceService({
    AudioRecorder? recorder,
    AudioPlayer? player,
    DateTime Function()? clock,
  })  : _recorder = recorder ?? AudioRecorder(),
        _player = player ?? AudioPlayer(),
        _clock = clock ?? DateTime.now {
    _bindPlayerStreams();
  }

  final AudioRecorder _recorder;
  final AudioPlayer _player;
  final DateTime Function() _clock;
  final StreamController<VoicePlaybackState> _playbackController =
      StreamController<VoicePlaybackState>.broadcast();

  final List<StreamSubscription<dynamic>> _subscriptions =
      <StreamSubscription<dynamic>>[];

  VoicePlaybackState _state = const VoicePlaybackState.idle();
  DateTime? _recordingStartedAt;
  String? _activeRecordingPath;

  void _bindPlayerStreams() {
    _subscriptions.add(
      _player.onPlayerStateChanged.listen((playerState) {
        _emit(
          _state.copyWith(
            isPlaying: playerState == PlayerState.playing,
            completed: false,
          ),
        );
      }),
    );
    _subscriptions.add(
      _player.onPositionChanged.listen((position) {
        _emit(_state.copyWith(position: position, completed: false));
      }),
    );
    _subscriptions.add(
      _player.onDurationChanged.listen((duration) {
        _emit(_state.copyWith(duration: duration, completed: false));
      }),
    );
    _subscriptions.add(
      _player.onPlayerComplete.listen((_) {
        _emit(
          VoicePlaybackState(
            isPlaying: false,
            position: _state.duration,
            duration: _state.duration,
            completed: true,
          ),
        );
      }),
    );
  }

  void _emit(VoicePlaybackState next) {
    _state = next;
    if (!_playbackController.isClosed) {
      _playbackController.add(next);
    }
  }

  @override
  Future<bool> hasPermission() async {
    return _recorder.hasPermission();
  }

  @override
  Future<void> startRecording() async {
    final allowed = await hasPermission();
    if (!allowed) {
      throw ApiException(
        'Microphone permission is required to record voice messages.',
        statusCode: 403,
      );
    }

    final dir = await getTemporaryDirectory();
    final timestamp = _clock().millisecondsSinceEpoch;
    final path = '${dir.path}${Platform.pathSeparator}aims_voice_$timestamp.m4a';

    await _recorder.start(
      const RecordConfig(encoder: AudioEncoder.aacLc),
      path: path,
    );
    _activeRecordingPath = path;
    _recordingStartedAt = _clock();
  }

  @override
  Future<VoiceRecording?> stopRecording() async {
    final startedAt = _recordingStartedAt;
    _recordingStartedAt = null;

    final recordedPath = await _recorder.stop();
    final path = recordedPath ?? _activeRecordingPath;
    _activeRecordingPath = null;

    if (path == null || path.isEmpty) return null;

    final elapsedSeconds = startedAt != null
        ? _clock().difference(startedAt).inSeconds.clamp(1, 3600)
        : 1;

    return VoiceRecording(
      path: path,
      durationSeconds: elapsedSeconds,
    );
  }

  @override
  Future<void> cancelRecording() async {
    _recordingStartedAt = null;
    final path = _activeRecordingPath;
    _activeRecordingPath = null;

    await _recorder.cancel();

    if (path != null && path.isNotEmpty) {
      final file = File(path);
      if (await file.exists()) {
        await file.delete();
      }
    }
  }

  @override
  Future<void> play(String path, {bool isAsset = false}) async {
    final source = isAsset ? AssetSource(path) : DeviceFileSource(path);
    await _player.play(source);
  }

  @override
  Future<void> pause() async {
    await _player.pause();
  }

  @override
  Future<void> stopPlayback() async {
    await _player.stop();
    _emit(const VoicePlaybackState.idle());
  }

  @override
  Future<void> seek(Duration position) async {
    await _player.seek(position);
    _emit(_state.copyWith(position: position, completed: false));
  }

  @override
  Stream<VoicePlaybackState> get playbackStream => _playbackController.stream;

  @override
  Future<void> dispose() async {
    for (final sub in _subscriptions) {
      await sub.cancel();
    }
    _subscriptions.clear();
    await _recorder.dispose();
    await _player.dispose();
    await _playbackController.close();
  }
}

/// Deterministic in-memory [VoiceService] for unit and widget tests.
///
/// Uses zero platform channels and drives [playbackStream] synchronously via a
/// broadcast [StreamController].
class FakeVoiceService implements VoiceService {
  FakeVoiceService({
    this.permissionGranted = true,
    this.nextRecordingDurationSeconds = 5,
    this.defaultPlaybackDuration = const Duration(seconds: 8),
    this.simulateError = false,
  });

  bool permissionGranted;
  int nextRecordingDurationSeconds;
  Duration defaultPlaybackDuration;
  bool simulateError;

  final StreamController<VoicePlaybackState> _playbackController =
      StreamController<VoicePlaybackState>.broadcast();

  bool _isRecording = false;
  int _recordingCounter = 0;
  String? _activeRecordingPath;
  String? lastPlayedPath;
  bool? lastPlayedIsAsset;
  bool disposed = false;

  VoicePlaybackState _state = const VoicePlaybackState.idle();

  bool get isRecording => _isRecording;
  VoicePlaybackState get currentState => _state;

  void _emit(VoicePlaybackState next) {
    _state = next;
    if (!_playbackController.isClosed) {
      _playbackController.add(next);
    }
  }

  /// Test helper to push an arbitrary playback snapshot onto [playbackStream].
  void emitPlaybackState(VoicePlaybackState state) => _emit(state);

  /// Test helper to fire a playback completion event on [playbackStream].
  void simulatePlaybackComplete() {
    _emit(
      VoicePlaybackState(
        isPlaying: false,
        position: _state.duration,
        duration: _state.duration,
        completed: true,
      ),
    );
  }

  @override
  Future<bool> hasPermission() async => permissionGranted;

  @override
  Future<void> startRecording() async {
    if (simulateError) {
      throw ApiException('Simulated recording failure.', statusCode: 500);
    }
    if (!permissionGranted) {
      throw ApiException(
        'Microphone permission is required to record voice messages.',
        statusCode: 403,
      );
    }
    _recordingCounter++;
    _isRecording = true;
    _activeRecordingPath = '/tmp/fake_voice_$_recordingCounter.m4a';
  }

  @override
  Future<VoiceRecording?> stopRecording() async {
    if (!_isRecording || _activeRecordingPath == null) return null;
    final path = _activeRecordingPath!;
    _isRecording = false;
    _activeRecordingPath = null;
    return VoiceRecording(
      path: path,
      durationSeconds: nextRecordingDurationSeconds,
    );
  }

  @override
  Future<void> cancelRecording() async {
    _isRecording = false;
    _activeRecordingPath = null;
  }

  @override
  Future<void> play(String path, {bool isAsset = false}) async {
    if (simulateError) {
      throw ApiException('Simulated playback failure.', statusCode: 500);
    }
    lastPlayedPath = path;
    lastPlayedIsAsset = isAsset;
    _emit(
      VoicePlaybackState(
        isPlaying: true,
        position: Duration.zero,
        duration: defaultPlaybackDuration,
        completed: false,
      ),
    );
  }

  @override
  Future<void> pause() async {
    _emit(_state.copyWith(isPlaying: false, completed: false));
  }

  @override
  Future<void> stopPlayback() async {
    _emit(const VoicePlaybackState.idle());
  }

  @override
  Future<void> seek(Duration position) async {
    _emit(_state.copyWith(position: position, completed: false));
  }

  @override
  Stream<VoicePlaybackState> get playbackStream => _playbackController.stream;

  @override
  Future<void> dispose() async {
    disposed = true;
    await _playbackController.close();
  }
}
