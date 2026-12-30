import '../../models/remote_model.dart';

/// Unified pure-Dart IR encoder interface for AC protocols.
abstract class AcIrEncoder {
  String get id;
  AcBrand get brand;
  String get displayName;
  int get minTemp => 16;
  int get maxTemp => 30;
  int get availableFanCount => 4;
  bool get supportsSwing => true;
  bool get supportsTempInFanMode => true;
  List<AcSwing> get supportedSwings => const [AcSwing.auto, AcSwing.mid];
  List<AcMode> get supportedModes => AcMode.values;

  IrSignal encode(AcDeviceState state, {bool? powerOverride});

  /// Ensure raw pulse/space array length is even (for Realme UI / ColorOS compatibility).
  static List<int> ensureEvenPattern(List<int> pattern, {int padSpaceUs = 35000}) {
    if (pattern.length.isEven) {
      return pattern;
    }
    return [...pattern, padSpaceUs];
  }

  /// Append bytes LSB-first using pulse-distance encoding.
  static void appendBytesLsb(
    List<int> pulses,
    List<int> bytes, {
    required int bitMark,
    required int oneSpace,
    required int zeroSpace,
  }) {
    for (final byte in bytes) {
      for (int bitIdx = 0; bitIdx < 8; bitIdx++) {
        final bit = (byte >> bitIdx) & 1;
        pulses.add(bitMark);
        pulses.add(bit == 1 ? oneSpace : zeroSpace);
      }
    }
  }

  /// Append bytes MSB-first using pulse-distance encoding.
  static void appendBytesMsb(
    List<int> pulses,
    List<int> bytes, {
    required int bitMark,
    required int oneSpace,
    required int zeroSpace,
  }) {
    for (final byte in bytes) {
      for (int bitIdx = 7; bitIdx >= 0; bitIdx--) {
        final bit = (byte >> bitIdx) & 1;
        pulses.add(bitMark);
        pulses.add(bit == 1 ? oneSpace : zeroSpace);
      }
    }
  }

  /// Sum checksum modulo 256 over [bytes] from index 0 to [bytes.length - 2].
  static int sumChecksum(List<int> bytes, {int? endExclusive}) {
    final limit = endExclusive ?? (bytes.length - 1);
    int sum = 0;
    for (int i = 0; i < limit; i++) {
      sum += bytes[i];
    }
    return sum & 0xFF;
  }
}
