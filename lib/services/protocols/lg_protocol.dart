import '../../models/remote_model.dart';
import 'ac_ir_encoder.dart';

/// LG 28-bit protocol (7 nibbles, MSB-first, 4-bit sum checksum).
class Lg28BitEncoder extends AcIrEncoder {
  static const int _hdrMark = 8400;
  static const int _hdrSpace = 4200;
  static const int _bitMark = 560;
  static const int _oneSpace = 1600;
  static const int _zeroSpace = 550;

  @override
  String get id => 'lg_28b';

  @override
  AcBrand get brand => AcBrand.lg;

  @override
  String get displayName => 'LG 28-bit (通用款 ★)';

  @override
  int get minTemp => 18;

  @override
  int get maxTemp => 30;

  /// Returns the 7 nibbles forming the 28-bit payload.
  List<int> buildNibbles(AcDeviceState state, {bool? powerOverride}) {
    final power = powerOverride ?? state.isPowerOn;
    if (!power) {
      return const [0x8, 0x8, 0xC, 0x0, 0x0, 0x5, 0x1];
    }

    final mode = switch (state.mode) {
      AcMode.cool => 0x0,
      AcMode.dry => 0x1,
      AcMode.fan => 0x2,
      AcMode.auto => 0x3,
      AcMode.heat => 0x4,
    };
    final tempNibble = (state.temp.clamp(minTemp, maxTemp) - 15) & 0x0F;
    final fanNibble = switch (state.fan) {
      0 => 0x0,
      1 => 0x2,
      2 => 0x4,
      _ => 0x5,
    };

    final n0 = 0x8;
    final n1 = 0x8;
    final n2 = 0x0;
    final n3 = (0x8 | (mode & 0x07)) & 0x0F;
    final n4 = tempNibble;
    final n5 = fanNibble;
    final n6 = (n2 + n3 + n4 + n5) & 0x0F;
    return [n0, n1, n2, n3, n4, n5, n6];
  }

  int buildFrame28(AcDeviceState state, {bool? powerOverride}) {
    final nibbles = buildNibbles(state, powerOverride: powerOverride);
    int value = 0;
    for (final n in nibbles) {
      value = (value << 4) | (n & 0x0F);
    }
    return value;
  }

  @override
  IrSignal encode(AcDeviceState state, {bool? powerOverride}) {
    final code = buildFrame28(state, powerOverride: powerOverride);
    final pulses = <int>[_hdrMark, _hdrSpace];
    for (int bitIdx = 27; bitIdx >= 0; bitIdx--) {
      final bit = (code >> bitIdx) & 1;
      pulses.add(_bitMark);
      pulses.add(bit == 1 ? _oneSpace : _zeroSpace);
    }
    pulses.add(_bitMark);
    pulses.add(35000);
    return IrSignal.raw(frequency: 38000, pattern: AcIrEncoder.ensureEvenPattern(pulses));
  }
}
