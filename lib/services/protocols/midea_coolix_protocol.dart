import '../../models/remote_model.dart';
import 'ac_ir_encoder.dart';

/// Coolix 24-bit (3-byte payload + 3-byte bitwise complement, sent twice).
/// Covers Midea, Toshiba, Carrier, Comfee, and many OEM units.
class Coolix24Encoder extends AcIrEncoder {
  static const int _hdrMark = 4400;
  static const int _hdrSpace = 4400;
  static const int _bitMark = 560;
  static const int _oneSpace = 1600;
  static const int _zeroSpace = 560;
  static const int _gapUs = 5200;

  @override
  String get id => 'coolix_24';

  @override
  AcBrand get brand => AcBrand.midea;

  @override
  String get displayName => '美的/东芝/开利 Coolix (3字节通用 ★)';

  @override
  int get minTemp => 17;

  @override
  int get maxTemp => 30;

  /// Returns 6 bytes: [b0, b1, b2, ~b0, ~b1, ~b2].
  List<int> buildFrame(AcDeviceState state, {bool? powerOverride}) {
    final power = powerOverride ?? state.isPowerOn;
    if (!power) {
      return const [0xB2, 0x7B, 0xE0, 0x4D, 0x84, 0x1F];
    }

    final fanBits = switch (state.fan) {
      0 => 0x09, // Low
      1 => 0x05, // Med
      2 => 0x03, // High
      _ => 0x0B, // Auto
    };

    final tempCode = _tempToGray(state.temp.clamp(minTemp, maxTemp));
    final modeBits = switch (state.mode) {
      AcMode.cool => 0x0,
      AcMode.dry => 0x1,
      AcMode.auto => 0x2,
      AcMode.heat => 0x3,
      AcMode.fan => 0x1,
    };

    final b0 = 0xB2;
    final b1 = ((fanBits << 4) | 0x0F) & 0xFF;
    final b2 = ((tempCode << 4) | (modeBits << 2)) & 0xFF;
    return [b0, b1, b2, (~b0) & 0xFF, (~b1) & 0xFF, (~b2) & 0xFF];
  }

  int _tempToGray(int temp) {
    const map = <int, int>{
      17: 0x0,
      18: 0x1,
      19: 0x3,
      20: 0x2,
      21: 0x6,
      22: 0x7,
      23: 0x5,
      24: 0x4,
      25: 0xC,
      26: 0xD,
      27: 0x9,
      28: 0x8,
      29: 0xA,
      30: 0xB,
    };
    return map[temp] ?? 0x4;
  }

  @override
  IrSignal encode(AcDeviceState state, {bool? powerOverride}) {
    final frame = buildFrame(state, powerOverride: powerOverride);
    final pulses = <int>[];
    for (int repeat = 0; repeat < 2; repeat++) {
      pulses.add(_hdrMark);
      pulses.add(_hdrSpace);
      AcIrEncoder.appendBytesMsb(
        pulses,
        frame,
        bitMark: _bitMark,
        oneSpace: _oneSpace,
        zeroSpace: _zeroSpace,
      );
      pulses.add(_bitMark);
      pulses.add(repeat == 0 ? _gapUs : 35000);
    }
    return IrSignal.raw(frequency: 38000, pattern: AcIrEncoder.ensureEvenPattern(pulses));
  }
}

/// Midea 48-bit (6-byte frame with sum checksum).
class Midea48Encoder extends AcIrEncoder {
  static const int _hdrMark = 4400;
  static const int _hdrSpace = 4400;
  static const int _bitMark = 560;
  static const int _oneSpace = 1600;
  static const int _zeroSpace = 560;

  @override
  String get id => 'midea_48';

  @override
  AcBrand get brand => AcBrand.midea;

  @override
  String get displayName => '美的 Midea 48-bit (6字节变频)';

  @override
  int get minTemp => 17;

  @override
  int get maxTemp => 30;

  List<int> buildFrame(AcDeviceState state, {bool? powerOverride}) {
    final power = powerOverride ?? state.isPowerOn;
    final temp = state.temp.clamp(minTemp, maxTemp);
    final mode = switch (state.mode) {
      AcMode.cool => 0x0,
      AcMode.dry => 0x1,
      AcMode.auto => 0x2,
      AcMode.heat => 0x3,
      AcMode.fan => 0x4,
    };
    final fan = switch (state.fan) {
      0 => 0x1,
      1 => 0x2,
      2 => 0x3,
      _ => 0x0,
    };

    final frame = <int>[
      0xA2,
      ((power ? 0x08 : 0x00) | (mode & 0x07)) & 0xFF,
      (((temp - 17) & 0x0F) | ((fan & 0x03) << 4)) & 0xFF,
      state.swing == AcSwing.auto ? 0x01 : 0x00,
      0x00,
      0x00,
    ];
    frame[5] = AcIrEncoder.sumChecksum(frame);
    return frame;
  }

  @override
  IrSignal encode(AcDeviceState state, {bool? powerOverride}) {
    final frame = buildFrame(state, powerOverride: powerOverride);
    final pulses = <int>[_hdrMark, _hdrSpace];
    AcIrEncoder.appendBytesLsb(
      pulses,
      frame,
      bitMark: _bitMark,
      oneSpace: _oneSpace,
      zeroSpace: _zeroSpace,
    );
    pulses.add(_bitMark);
    pulses.add(35000);
    return IrSignal.raw(frequency: 38000, pattern: AcIrEncoder.ensureEvenPattern(pulses));
  }
}
