import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// What the phone's own speaker looked like before a clip was played out loud.
///
/// [external] lists anything plugged in that would take the sound away from the
/// speaker: the microphone cannot hear a clip that is playing into headphones,
/// so the transcribe stops before it starts and says so.
@immutable
class SpeakerPrep {
  const SpeakerPrep({
    required this.volume,
    required this.maxVolume,
    required this.raised,
    required this.external,
  });

  /// The media volume the phone was left on, and the top of the scale.
  final int volume;
  final int maxVolume;

  /// True when the media volume was actually put at the top.
  final bool raised;

  /// "Bluetooth headphones", "wired headphones", "USB audio", and so on.
  final List<String> external;

  bool get speakerIsClear => external.isEmpty;

  String get externalName => external.join(' and ');

  /// The answer when the phone could not be asked at all: nothing plugged in,
  /// nothing raised. The transcribe still runs; it just cannot vouch for the
  /// route.
  static const SpeakerPrep unknown = SpeakerPrep(
    volume: -1,
    maxVolume: -1,
    raised: false,
    external: <String>[],
  );
}

/// Turns the phone's own loudspeaker up for one clip, and puts the phone back
/// the way it was afterwards.
///
/// Nothing here plays audio: the clip is played by the player, and this only
/// makes sure the sound leaves through the loudspeaker at the top of the media
/// volume, where the microphone can hear it.
class SpeakerAudio {
  SpeakerAudio({MethodChannel channel = const MethodChannel(channelName)})
    : _channel = channel;

  static const String channelName =
      'com.ahmedshaban.voicenotesflutter/speaker_audio';

  final MethodChannel _channel;

  /// Raises the media volume and answers what the output looks like. Never
  /// throws: a phone that refuses is still worth a try.
  Future<SpeakerPrep> prepare() async {
    try {
      final answer = await _channel.invokeMapMethod<String, Object?>('prepare');
      if (answer == null) return SpeakerPrep.unknown;
      final external =
          (answer['external'] as List<Object?>? ?? const <Object?>[])
              .whereType<String>()
              .toList(growable: false);
      return SpeakerPrep(
        volume: (answer['volume'] as num?)?.toInt() ?? -1,
        maxVolume: (answer['maxVolume'] as num?)?.toInt() ?? -1,
        raised: answer['raised'] == true,
        external: external,
      );
    } on MissingPluginException {
      return SpeakerPrep.unknown;
    } catch (_) {
      return SpeakerPrep.unknown;
    }
  }

  /// Puts the volume and the routing back. Safe to call more than once, and
  /// safe when [prepare] never ran.
  Future<void> restore() async {
    try {
      await _channel.invokeMethod<void>('restore');
    } catch (_) {}
  }
}
