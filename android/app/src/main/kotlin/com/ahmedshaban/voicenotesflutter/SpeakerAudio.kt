package com.ahmedshaban.voicenotesflutter

import android.content.Context
import android.media.AudioDeviceInfo
import android.media.AudioManager
import android.util.Log
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Gets the phone's own loudspeaker ready to be heard by the microphone.
 *
 * A transcribe plays the recording out loud and lets the recogniser listen to
 * it, so the sound has to leave through the loudspeaker at a volume the
 * microphone can pick up. This raises the media volume to the top, undoes any
 * call-style routing that would send the clip to the earpiece, and says when
 * something is plugged in that would take the sound away from the speaker
 * altogether. [restore] puts the phone back exactly as it was.
 *
 * Nothing here plays or records anything.
 */
class SpeakerAudio(private val context: Context) : MethodChannel.MethodCallHandler {

    private var channel: MethodChannel? = null

    /** The volume and mode the phone had before the first [prepare], or -1. */
    private var savedVolume = -1
    private var savedMode = AudioManager.MODE_INVALID

    fun register(messenger: BinaryMessenger) {
        val created = MethodChannel(messenger, CHANNEL)
        channel = created
        created.setMethodCallHandler(this)
    }

    /** Puts the phone back if the activity goes away mid-transcribe. */
    fun dispose() {
        channel?.setMethodCallHandler(null)
        channel = null
        restore()
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "prepare" -> result.success(prepare())
            "restore" -> {
                restore()
                result.success(null)
            }
            "outputs" -> result.success(externalOutputs())
            else -> result.notImplemented()
        }
    }

    // ------------------------------------------------------------- answering

    private fun audio(): AudioManager? = try {
        context.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
    } catch (error: Exception) {
        null
    }

    private fun prepare(): Map<String, Any?> {
        val manager = audio()
        if (manager == null) {
            return mapOf("ok" to false, "external" to emptyList<String>())
        }
        if (savedVolume < 0) {
            savedVolume = try {
                manager.getStreamVolume(AudioManager.STREAM_MUSIC)
            } catch (error: Exception) {
                -1
            }
            savedMode = manager.mode
        }

        var max = -1
        var volume = savedVolume
        var raised = false
        try {
            max = manager.getStreamMaxVolume(AudioManager.STREAM_MUSIC)
            if (max > 0) {
                manager.setStreamVolume(AudioManager.STREAM_MUSIC, max, 0)
                volume = manager.getStreamVolume(AudioManager.STREAM_MUSIC)
                raised = volume >= max
            }
        } catch (error: Exception) {
            Log.w(TAG, "could not raise the media volume: ${error.javaClass.simpleName}")
        }

        // A phone that was left in a call route would play the clip into the
        // earpiece, where the microphone barely hears it. Media playback is not
        // routed by the call mode, but putting it back costs nothing and it is
        // the difference between a clip that is heard and one that is not.
        try {
            manager.mode = AudioManager.MODE_NORMAL
            speakerphoneOn(manager)
        } catch (error: Exception) {
            Log.w(TAG, "could not reset the audio routing: ${error.javaClass.simpleName}")
        }

        val external = externalOutputs()
        Log.i(TAG, "prepare: volume=$volume max=$max raised=$raised external=$external")
        return mapOf(
            "ok" to true,
            "maxVolume" to max,
            "volume" to volume,
            "raised" to raised,
            "external" to external,
        )
    }

    /** The earpiece/speaker choice is deprecated and still the only switch a
     *  phone that was left in a call route understands. */
    @Suppress("DEPRECATION")
    private fun speakerphoneOn(manager: AudioManager) {
        manager.isSpeakerphoneOn = true
    }

    private fun restore() {
        val manager = audio() ?: return
        if (savedVolume >= 0) {
            try {
                manager.setStreamVolume(AudioManager.STREAM_MUSIC, savedVolume, 0)
            } catch (error: Exception) {
                Log.w(TAG, "could not restore the media volume: ${error.javaClass.simpleName}")
            }
        }
        if (savedMode != AudioManager.MODE_INVALID) {
            try {
                manager.mode = savedMode
            } catch (error: Exception) {
            }
        }
        savedVolume = -1
        savedMode = AudioManager.MODE_INVALID
    }

    /**
     * What is plugged in that would take the sound away from the loudspeaker.
     * The earpiece is never counted: it is listed as an output on almost every
     * phone whether or not anything is using it.
     */
    private fun externalOutputs(): List<String> {
        val manager = audio() ?: return emptyList()
        val devices = try {
            manager.getDevices(AudioManager.GET_DEVICES_OUTPUTS).toList()
        } catch (error: Exception) {
            return emptyList()
        }
        val labels = LinkedHashSet<String>()
        for (device in devices) {
            val label = label(device.type) ?: continue
            labels.add(label)
        }
        return labels.toList()
    }

    private fun label(type: Int): String? = when (type) {
        AudioDeviceInfo.TYPE_BUILTIN_SPEAKER,
        AudioDeviceInfo.TYPE_BUILTIN_EARPIECE,
        -> null

        AudioDeviceInfo.TYPE_BLUETOOTH_A2DP,
        AudioDeviceInfo.TYPE_BLUETOOTH_SCO,
        AudioDeviceInfo.TYPE_BLE_HEADSET,
        AudioDeviceInfo.TYPE_BLE_SPEAKER,
        AudioDeviceInfo.TYPE_BLE_BROADCAST,
        -> "Bluetooth headphones"

        AudioDeviceInfo.TYPE_WIRED_HEADPHONES,
        AudioDeviceInfo.TYPE_WIRED_HEADSET,
        -> "wired headphones"

        AudioDeviceInfo.TYPE_USB_HEADSET,
        AudioDeviceInfo.TYPE_USB_DEVICE,
        AudioDeviceInfo.TYPE_USB_ACCESSORY,
        -> "USB audio"

        AudioDeviceInfo.TYPE_HEARING_AID -> "a hearing aid"

        else -> null
    }

    companion object {
        private const val TAG = "VoiceNotesSpeaker"
        private const val CHANNEL = "com.ahmedshaban.voicenotesflutter/speaker_audio"
    }
}
