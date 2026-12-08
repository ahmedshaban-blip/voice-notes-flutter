import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// What the native side said about a saved file.
enum FileTranscriptionStatus {
  /// The recogniser read the file itself and heard words.
  ok,

  /// This Android version or this phone's recogniser cannot take a file.
  unsupported,

  /// It took the file but heard nothing.
  empty,

  /// It refused with an error code.
  error,

  /// It never answered.
  timeout,
}

@immutable
class FileTranscription {
  const FileTranscription(
    this.status, {
    this.text = '',
    this.detail = '',
  });

  final FileTranscriptionStatus status;
  final String text;

  /// One short line for the developer and for the app's own status message.
  final String detail;

  bool get ok => status == FileTranscriptionStatus.ok && text.trim().isNotEmpty;

  static const FileTranscription unsupported = FileTranscription(
    FileTranscriptionStatus.unsupported,
    detail: 'This phone cannot hand a file to the recogniser.',
  );

  @override
  String toString() => 'FileTranscription($status, ${text.isEmpty ? detail : text})';
}

/// Asks the phone's own speech recogniser to read a saved audio file instead of
/// the microphone, through `RecognizerIntent.EXTRA_AUDIO_SOURCE` (API 33+).
///
/// The Android docs say plainly that a recogniser implementation may ignore
/// that extra, so this never assumes success: every failure comes back as a
/// status the editor can fall back from. Nothing here is a promise that the
/// file was understood.
class FileTranscriber {
  FileTranscriber({MethodChannel? channel})
      : _channel = channel ??
            const MethodChannel('com.ahmedshaban.voicenotesflutter/file_transcriber');

  final MethodChannel _channel;

  Future<FileTranscription> transcribe(
    String path, {
    String? localeId,
    Duration timeout = const Duration(seconds: 90),
  }) async {
    try {
      final raw = await _channel
          .invokeMethod<Map<Object?, Object?>>('transcribe', <String, Object?>{
            'path': path,
            if (localeId != null && localeId.isNotEmpty) 'locale': localeId,
            'timeoutMs': timeout.inMilliseconds,
          })
          .timeout(timeout + const Duration(seconds: 10));
      if (raw == null) {
        // No handler on the other side: a test build, or a platform without
        // the channel.
        return FileTranscription.unsupported;
      }
      final status = (raw['status'] ?? '').toString();
      final text = (raw['text'] ?? '').toString();
      final detail = (raw['detail'] ?? '').toString();
      return FileTranscription(
        switch (status) {
          'ok' => FileTranscriptionStatus.ok,
          'unsupported' => FileTranscriptionStatus.unsupported,
          'empty' => FileTranscriptionStatus.empty,
          'timeout' => FileTranscriptionStatus.timeout,
          _ => FileTranscriptionStatus.error,
        },
        text: text,
        detail: detail,
      );
    } on MissingPluginException {
      return FileTranscription.unsupported;
    } on TimeoutException {
      return const FileTranscription(
        FileTranscriptionStatus.timeout,
        detail: 'The recogniser never answered.',
      );
    } on PlatformException catch (error) {
      return FileTranscription(
        FileTranscriptionStatus.error,
        detail: error.message ?? error.code,
      );
    } catch (error) {
      return FileTranscription(
        FileTranscriptionStatus.error,
        detail: '$error',
      );
    }
  }
}
