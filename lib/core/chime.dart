import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';

/// The same soft layered chime the web app synthesized with the Web Audio API
/// (C5-E5-G5-C6, 0.13 s apart), rendered once to a WAV in memory. No audio asset needed.
class Chime {
  static Uint8List? _wav;
  static final AudioPlayer _player = AudioPlayer();

  static Uint8List _render() {
    const sampleRate = 22050;
    const notes = [523.25, 659.25, 783.99, 1046.5];
    const step = 0.13;
    const length = 2.6; // seconds
    final total = (sampleRate * length).round();
    final samples = Float64List(total);

    for (var n = 0; n < notes.length; n++) {
      final start = n * step;
      for (var i = 0; i < total; i++) {
        final t = i / sampleRate - start;
        if (t < 0 || t > 2.1) continue;
        // 0 -> 0.12 over 50 ms, then exponential decay to 0.001 at 2 s (matches the original gain envelope).
        final gain = t < 0.05 ? 0.12 * (t / 0.05) : 0.12 * math.pow(0.001 / 0.12, (t - 0.05) / 1.95);
        samples[i] += gain * math.sin(2 * math.pi * notes[n] * t);
      }
    }

    final data = ByteData(44 + total * 2);
    void ascii(int offset, String s) {
      for (var i = 0; i < s.length; i++) {
        data.setUint8(offset + i, s.codeUnitAt(i));
      }
    }

    ascii(0, 'RIFF');
    data.setUint32(4, 36 + total * 2, Endian.little);
    ascii(8, 'WAVE');
    ascii(12, 'fmt ');
    data.setUint32(16, 16, Endian.little);
    data.setUint16(20, 1, Endian.little); // PCM
    data.setUint16(22, 1, Endian.little); // mono
    data.setUint32(24, sampleRate, Endian.little);
    data.setUint32(28, sampleRate * 2, Endian.little);
    data.setUint16(32, 2, Endian.little);
    data.setUint16(34, 16, Endian.little);
    ascii(36, 'data');
    data.setUint32(40, total * 2, Endian.little);
    for (var i = 0; i < total; i++) {
      final v = (samples[i].clamp(-1.0, 1.0) * 32767).round();
      data.setInt16(44 + i * 2, v, Endian.little);
    }
    return data.buffer.asUint8List();
  }

  /// Plays the reveal chime. Never throws: a muted phone or missing audio focus must not break the screen.
  static Future<void> play() async {
    try {
      _wav ??= _render();
      await _player.stop();
      await _player.play(BytesSource(_wav!, mimeType: 'audio/wav'));
    } catch (_) {}
  }
}
