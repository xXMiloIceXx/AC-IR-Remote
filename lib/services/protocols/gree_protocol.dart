import '../../models/remote_model.dart';
import 'ac_ir_encoder.dart';

/// Gree YAC/YB1F 8-byte protocol (split as 4B + 3-bit '010' + 20ms gap + 4B).
class GreeYacEncoder extends AcIrEncoder {
  static const int _hdrMark = 9000;
  static const int _hdrSpace = 4500;
  static const int _bitMark = 620;
  static const int _oneSpace = 1600;
  static const int _zeroSpace = 540;
  static const int _gapUs = 20000;

  @override
  String get id => 'gree_yac';

  @override
  AcBrand get brand => AcBrand.gree;

  @override
  String get displayName => '格力 Gree YAC/YB1F (8字节通用 ★)';

  List<int> buildFrame(AcDeviceState state, {bool? powerOverride}) {
    final power = powerOverride ?? state.isPowerOn;
    final temp = state.temp.clamp(minTemp, maxTemp);
    final mode = switch (state.mode) {
      AcMode.auto => 0,
      AcMode.cool => 1,
      AcMode.dry => 2,
      AcMode.fan => 3,
      AcMode.heat => 4,
    };
    final fan = switch (state.fan) {
      0 => 1,
      1 => 2,
      2 => 3,
      _ => 0,
    };
    final swingBit = state.swing == AcSwing.auto ? 0x40 : 0x00;

    final b0 = (mode & 0x07) | (power ? 0x08 : 0x00) | ((fan & 0x03) << 4) | swingBit;
    final b1 = (temp - 16) & 0x0F;
    final b2 = 0x20;
    final b3 = 0x50;
    final b4 = state.swing == AcSwing.auto ? 0x01 : 0x00;
    final b5 = 0x20;
    final b6 = 0x00;

    final checksum = computeChecksum(mode: mode, power: power, tempOffset: b1, b4: b4);
    final b7 = (checksum << 4) & 0xF0;

    return [b0, b1, b2, b3, b4, b5, b6, b7];
  }

  static int computeChecksum({
    required int mode,
    required bool power,
    required int tempOffset,
    int b4 = 0,
  }) {
    return ((mode & 0x07) + tempOffset + (power ? 8 : 0) + 10 - (b4 & 0x0F)) & 0x0F;
  }

  @override
  IrSignal encode(AcDeviceState state, {bool? powerOverride}) {
    final frame = buildFrame(state, powerOverride: powerOverride);
    final pulses = <int>[_hdrMark, _hdrSpace];

    AcIrEncoder.appendBytesLsb(
      pulses,
      frame.sublist(0, 4),
      bitMark: _bitMark,
      oneSpace: _oneSpace,
      zeroSpace: _zeroSpace,
    );

    // Gree separator bits: 0, 1, 0
    for (final bit in const [0, 1, 0]) {
      pulses.add(_bitMark);
      pulses.add(bit == 1 ? _oneSpace : _zeroSpace);
    }
    pulses.add(_bitMark);
    pulses.add(_gapUs);

    AcIrEncoder.appendBytesLsb(
      pulses,
      frame.sublist(4, 8),
      bitMark: _bitMark,
      oneSpace: _oneSpace,
      zeroSpace: _zeroSpace,
    );
    pulses.add(_bitMark);
    pulses.add(35000);

    return IrSignal.raw(frequency: 38000, pattern: AcIrEncoder.ensureEvenPattern(pulses));
  }
}
