import '../../models/remote_model.dart';
import 'ac_ir_encoder.dart';

/// Haier YR-W02 14-byte (112-bit) MSB-first protocol.
class HaierYrw02Encoder extends AcIrEncoder {
  static const int _hdrMark1 = 3000;
  static const int _hdrSpace1 = 3000;
  static const int _hdrMark2 = 3000;
  static const int _hdrSpace2 = 4300;
  static const int _bitMark = 520;
  static const int _oneSpace = 1650;
  static const int _zeroSpace = 650;

  @override
  String get id => 'haier_yrw02';

  @override
  AcBrand get brand => AcBrand.haier;

  @override
  String get displayName => '海尔 Haier YR-W02 (14字节通用 ★)';

  List<int> buildFrame(AcDeviceState state, {bool? powerOverride}) {
    final power = powerOverride ?? state.isPowerOn;
    final temp = state.temp.clamp(minTemp, maxTemp);
    final mode = switch (state.mode) {
      AcMode.auto => 0,
      AcMode.cool => 1,
      AcMode.dry => 2,
      AcMode.heat => 4,
      AcMode.fan => 6,
    };
    final fan = switch (state.fan) {
      0 => 3, // Low
      1 => 2, // Med
      2 => 1, // High
      _ => 5, // Auto
    };
    final swing = state.swing == AcSwing.auto ? 0x0C : 0x00;

    final frame = <int>[
      0xA6,
      (((temp - 16) & 0x0F) << 4) | swing,
      0x00,
      0x00,
      power ? 0x40 : 0x00,
      ((fan & 0x07) << 5),
      0x00,
      ((mode & 0x07) << 5),
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
      0x00,
    ];
    frame[13] = AcIrEncoder.sumChecksum(frame);
    return frame;
  }

  @override
  IrSignal encode(AcDeviceState state, {bool? powerOverride}) {
    final frame = buildFrame(state, powerOverride: powerOverride);
    final pulses = <int>[_hdrMark1, _hdrSpace1, _hdrMark2, _hdrSpace2];
    AcIrEncoder.appendBytesMsb(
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
