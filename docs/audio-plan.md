# Audio increment: working notes (Voice Notes Flutter)

State when this was written: collections increment shipped. Commit 3cf7733 on main,
APK 1.0.3 (versionCode 4) delivered to parent. 87 tests green, analyze clean.
Local tree matches main. Next: audio for dictations (parent's request, 7:42 PM).

## What the platform actually allows (researched, 7:59 PM)

- `android.speech.SpeechRecognizer` normally listens to the microphone. There is no
  public "recognise this file" call.
- `RecognizerIntent.EXTRA_AUDIO_SOURCE` (a `ParcelFileDescriptor` to an audio file,
  plus `EXTRA_AUDIO_SOURCE_CHANNEL_COUNT`, `_ENCODING`, `_SAMPLING_RATE`) exists, but
  the docs say plainly: "Depending on the recognizer implementation, this value may
  have no effect." The Google on-device recogniser is not documented to honour it, so
  a re-transcribe button built on it can silently do nothing.
- `speech_to_text` (the plugin already in the app) does not expose custom intent extras,
  so using EXTRA_AUDIO_SOURCE would need a small Kotlin platform channel of our own.
- Reliable fallback that needs no special support: play the saved audio out loud while
  the recogniser listens on the mic. Works everywhere, quality depends on the speaker
  and the room, and it is slow (real time). Must be labelled as exactly that.

Decision for the build: ship playback (fully reliable) + re-transcribe that plays the
file to the recogniser, labelled honestly. Do NOT ship a button that pretends to feed
the file to the recogniser unless it was proven on a device.

## Plan

1. Deps: `record` (AAC/m4a recording, Android MediaRecorder/MediaCodec, no NDK) and
   `just_audio` or `audioplayers` for playback. Check that `flutter build apk` stays
   green with the pinned `path_provider_android` 2.2.7; both are Gradle-only plugins.
2. Storage: `<app support>/audio/<noteId>/<epochMs>.m4a`, mono, 32 kbps AAC is plenty
   for speech and keeps a 10-minute note around 2.5 MB. Delete the folder with the note.
3. Document: keep `notes.json` exactly as it is (version 2) and store recordings in a
   separate `recordings.json` index (id, noteId, path, ms, createdAt) so an older build
   reading the notes file never trips over audio fields.
4. Editor: a small recorder row under the mic dock: record/stop, play/pause, duration,
   and "Re-transcribe (plays it aloud)" with a one-line explanation. Insert the result
   at the caret using the existing `writeSegment` path so nothing already in the note is
   destroyed.
5. Backup: the JSON backup carries notes + collections only. Audio is NOT in it. Say so
   in the app (a line in the backup result message) and offer a second action that
   exports a zip of the JSON plus the audio files, or copies the audio folder out
   through SAF. Do not let the JSON backup look like it carries audio.
6. Tests: recording index round trip, deleting a note removes its recordings, playback
   widget states, re-transcribe inserts at the caret without replacing text, and a test
   that the JSON backup does not claim to carry audio.

## Constraints remembered from earlier increments

- Build: `flutter build apk --release --target-platform android-arm64`; may fail once or
  twice (Gradle daemon) - retry before diagnosing. Run it in the background with output
  to /tmp/build.log so the 120 s call limit does not eat the log.
- Same debug key so it installs over 1.0.2/1.0.3.
- Goldens: `flutter test tool/screenshots/screenshots_test.dart --update-goldens`, then
  look at the PNGs with `tools read`.
- Repo upload: cloud browser, GitHub upload page, base64 chunks in `window.__parts`
  (each script file <= 240 KB), then `upload.js` sets the file input, then set
  `#commit-summary-input`, then click the "Commit changes" button, then verify with the
  GitHub API (the page bounces back to /upload either way).

## Progress log

- Deps added: `record` 7.2.0, `just_audio` 0.10.6 (`flutter pub add`), `path_provider_android`
  still pinned at 2.2.7. `flutter analyze` clean.
- `lib/models/recording.dart`: `Recording` (id, noteId, fileName, durationMs, created) and
  `RecordingsIndex` (own JSON file, `recordings.json`, version 1, tolerates a broken index).
- `lib/data/recordings_repository.dart`: `RecordingsRepository` interface with a file
  implementation (`recordings.json` + `audio/` folder beside `notes.json`, atomic write,
  keeps a `.corrupt` copy) and a memory implementation for tests.
- `lib/services/audio_service.dart`: `AudioRecorderService` (record plugin, AAC-LC mono
  32 kbps 44.1 kHz, own stopwatch for duration) and `AudioPlayerService` (just_audio,
  load/play/pause/stop, position + total + playing).
- Release build with the two new plugins was started twice and cut off by the 120 s call
  limit before finishing (no errors in /tmp/build2.log). First job next run: run the build
  again (Gradle caches what it did) and confirm it still succeeds.

Still to do: controller wiring (recordings index in `NotesController`, add on dictation
stop, delete with the note, prune files with no entry), editor UI (record/play/re-transcribe
row), honest re-transcribe via speaker playback, backup honesty (JSON carries notes +
collections only), tests, version 1.0.4, build, commit, report.

## Second increment: the standalone recorder (1.0.6, Dec 8)

Ahmed asked for a voice clip he records on its own: a separate record button,
no recogniser involved, played back inside the note, transcribed only if he
wants the words, and the audio stays after it is transcribed. A note can hold
more than one recording, each on its own row.

What was built:

- `Recording.source` (`dictation` / `standalone`), written to `recordings.json`
  as `source`; index version 2. A version 1 index reads back as dictation, so
  nothing already saved changes meaning.
- `RecordingsPanel` replaces the single `RecordingRow`: a Record button, then
  one row per recording with play/pause, position and length, Transcribe and
  Delete. Newest first. The old `recording_row.dart` is gone.
- The clip recorder is the same `record` plugin, run alone. Nothing shares the
  microphone with the recogniser, which is the conflict the dictation audio has.
  Starting a clip stops dictation first, and starting dictation stops a clip.
- Dictation audio is now actually captured: `_startDictation` calls
  `_startAudio()`. In 1.0.5 that call only existed inside the old
  re-transcribe, so a plain dictation never wrote a file even though the app
  said it did. It still refuses gracefully when Android will not give the
  recorder the microphone while the recogniser holds it.
- Transcribe tries the file first: `FileTranscriber` (Dart) → MethodChannel
  `com.ahmedshaban.voicenotesflutter/file_transcriber` → `FileTranscriber.kt`,
  which builds a `RecognizerIntent` with `EXTRA_AUDIO_SOURCE` (API 33+), the
  AAC-LC/mono/44.1 kHz format hints the app records, and a timeout. Any refusal
  (`unsupported`, `empty`, `error`, `timeout`) falls back to playing the clip
  out loud while the recogniser listens, which is what 1.0.5 shipped for
  re-transcribe. The app says which route it used, in the status line.
- Audio still stays out of the JSON backup: `notes.json` carries notes,
  collections and settings only, exactly as before.

Not verified: no Android device here, so the `EXTRA_AUDIO_SOURCE` route has
never been exercised against a real recogniser. The Android docs warn a
recogniser may ignore the extra, which is why the fallback is automatic and the
status line names the route. Whether the A15's service decodes AAC through that
route is the one thing to test on the phone.

Tests: 104 green, `flutter analyze` clean, 13 goldens (one new:
`phone_editor_recordings_light.png`, a note with a dictation recording and a
voice clip).
