import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Whether this phone can turn a saved recording into words at all.
///
/// The native side answers with a reason, so the panel can say exactly what is
/// missing instead of offering a button that fails later.
@immutable
class TranscribeSupport {
  const TranscribeSupport._(this.available, this.reason);

  const TranscribeSupport.supported() : this._(true, null);

  const TranscribeSupport.unavailable(String reason) : this._(false, reason);

  final bool available;

  /// `androidVersion` on a phone older than Android 13, `noRecognizer` when no
  /// speech service is installed, `plugin` when the native side is not there.
  final String? reason;

  /// The line the panel shows on a phone that cannot read a recording.
  String get message {
    switch (reason) {
      case 'androidVersion':
        return 'Transcribing a saved recording needs Android 13 or newer. '
            'This phone cannot read one.';
      case 'noRecognizer':
        return 'This phone has no speech recogniser that can read a recording. '
            'Enable Google speech services, then reopen the note.';
      default:
        return 'Transcribing a saved recording is not available on this phone.';
    }
  }
}

/// What came of asking the phone to read one recording.
///
/// Either [text] holds the words, or [code] and [message] say why there are
/// none. Nothing here is guessed: the message comes from the native side.
@immutable
class FileTranscriptionResult {
  const FileTranscriptionResult.ready(String this.text) : code = null, message = '';

  const FileTranscriptionResult.failed(String this.code, String this.message) : text = null;

  final String? text;
  final String? code;
  final String message;

  bool get ok => text != null;

  /// Failures worth one more try: the recogniser was still closing a session,
  /// or another app held it for a moment.
  bool get isRetryable => code == 'session' || code == 'busy';
}

/// Reads a saved recording through Android's own speech recogniser, as a file.
///
/// Nothing is played out loud and the microphone is never opened: the clip is
/// decoded to PCM and handed to the recogniser as an audio source, so
/// headphones, Bluetooth, silent mode and a noisy room make no difference.
class FileTranscriptionService {
  FileTranscriptionService({MethodChannel channel = const MethodChannel(channelName)})
      : _channel = channel;

  static const String channelName =
      'com.ahmedshaban.voicenotesflutter/audio_file_transcribe';

  final MethodChannel _channel;

  Future<TranscribeSupport>? _support;

  /// Asks the phone once; the answer cannot change while the app is running.
  Future<TranscribeSupport> support() => _support ??= _ask();

  Future<TranscribeSupport> _ask() async {
    try {
      final answer = await _channel.invokeMapMethod<String, Object?>('isAvailable');
      if (answer == null) return const TranscribeSupport.unavailable('unknown');
      if (answer['available'] == true) return const TranscribeSupport.supported();
      final reason = answer['reason'];
      return TranscribeSupport.unavailable(reason is String ? reason : 'unknown');
    } on MissingPluginException {
      return const TranscribeSupport.unavailable('plugin');
    } catch (_) {
      return const TranscribeSupport.unavailable('unknown');
    }
  }

  /// Asks the phone to read [path] and give back its words.
  Future<FileTranscriptionResult> transcribe({
    required String path,
    String? localeId,
  }) async {
    try {
      final answer = await _channel.invokeMapMethod<String, Object?>(
        'transcribe',
        <String, Object?>{'path': path, 'localeId': localeId},
      );
      if (answer == null) {
        return const FileTranscriptionResult.failed(
          'unknown',
          'The recogniser gave no answer',
        );
      }
      if (answer['ok'] == true) {
        final text = answer['text'];
        return FileTranscriptionResult.ready(text is String ? text : '');
      }
      final code = answer['code'];
      final message = answer['message'];
      return FileTranscriptionResult.failed(
        code is String ? code : 'unknown',
        message is String && message.trim().isNotEmpty
            ? message.trim()
            : 'Speech recognition failed',
      );
    } on MissingPluginException {
      return const FileTranscriptionResult.failed(
        'plugin',
        'This phone cannot read a recording',
      );
    } on PlatformException catch (error) {
      return FileTranscriptionResult.failed(
        'platform',
        'Speech recognition failed: ${error.message ?? error.code}',
      );
    } catch (error) {
      return FileTranscriptionResult.failed(
        'other',
        'Speech recognition failed: $error',
      );
    }
  }
}
