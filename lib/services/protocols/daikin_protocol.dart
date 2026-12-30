import '../../models/remote_model.dart';
import 'ac_ir_encoder.dart';

const int _daikinHdrMark = 3650;
const int _daikinHdrSpace = 1623;
const int _daikinBitMark = 428;
const int _daikinOneSpace = 1280;
const int _daikinZeroSpace = 428;
const int _daikinGapUs = 29000;

int _daikinMode(AcMode mode) => switch (mode) {
      AcMode.auto => 0x0,
      AcMode.dry => 0x2,
      AcMode.cool => 0x3,
      AcMode.heat => 0x4,
      AcMode.fan => 0x6,
    };

int _daikinFan(int fanIndex) => switch (fanIndex) {
      0 => 0x3,
      1 => 0x5,
      2 => 0x7,
      _ => 0xA,
    };

List<int> _encodeDaikinFrames(List<List<int>> frames) {
  final pulses = <int>[];
  for (int i = 0; i < frames.length; i++) {
    pulses.add(_daikinHdrMark);
    pulses.add(_daikinHdrSpace);
    AcIrEncoder.appendBytesLsb(
      pulses,
      frames[i],
      bitMark: _daikinBitMark,
      oneSpace: _daikinOneSpace,
      zeroSpace: _daikinZeroSpace,
    );
    pulses.add(_daikinBitMark);
    pulses.add(i < frames.length - 1 ? _daikinGapUs : 35000);
  }
  return AcIrEncoder.ensureEvenPattern(pulses);
}

/// Daikin ARC433 / 280-bit (35-byte, 3-frame: 8B + 8B + 19B).
class DaikinArc433Encoder extends AcIrEncoder {
  @override
  String get id => 'daikin_arc433';

  @override
  AcBrand get brand => AcBrand.daikin;

  @override
  String get displayName => '大金 Daikin ARC433 (35字节通用款)';

  @override
  int get minTemp => 18;

  @override
  int get maxTemp => 32;

  List<List<int>> buildFrames(AcDeviceState state, {bool? powerOverride}) {
    final power = powerOverride ?? state.isPowerOn;
    final temp = state.temp.clamp(minTemp, maxTemp);
    final mode = _daikinMode(state.mode);
    final fan = _daikinFan(state.fan);
    final swing = state.swing == AcSwing.auto ? 0x0F : 0x00;

    final frame1 = <int>[0x11, 0xDA, 0x27, 0x00, 0xC5, 0x00, 0x00, 0x00];
    frame1[7] = AcIrEncoder.sumChecksum(frame1);

    final frame2 = <int>[0x11, 0xDA, 0x27, 0x00, 0x42, 0x00, 0x00, 0x00];
    frame2[7] = AcIrEncoder.sumChecksum(frame2);

    final frame3 = <int>[
      0x11, 0xDA, 0x27, 0x00, 0x00,
      ((mode << 4) | 0x08 | (power ? 1 : 0)) & 0xFF,
      (temp * 2) & 0xFF,
      0x00,
      ((fan << 4) | swing) & 0xFF,
      0x00,
      0x00,
      0x06,
      0x60,
      0x00,
      0x00,
      0xC1,
      0x80,
      0x00,
      0x00,
    ];
    frame3[18] = AcIrEncoder.sumChecksum(frame3);

    return [frame1, frame2, frame3];
  }

  @override
  IrSignal encode(AcDeviceState state, {bool? powerOverride}) {
    final frames = buildFrames(state, powerOverride: powerOverride);
    return IrSignal.raw(frequency: 38000, pattern: _encodeDaikinFrames(frames));
  }
}

/// Daikin 152-bit (19-byte, single frame).
class Daikin152Encoder extends AcIrEncoder {
  @override
  String get id => 'daikin_152';

  @override
  AcBrand get brand => AcBrand.daikin;

  @override
  String get displayName => '大金 Daikin 152-bit (19字节新款变频)';

  @override
  int get minTemp => 18;

  @override
  int get maxTemp => 32;

  List<int> buildFrame(AcDeviceState state, {bool? powerOverride}) {
    final power = powerOverride ?? state.isPowerOn;
    final temp = state.temp.clamp(minTemp, maxTemp);
    final mode = _daikinMode(state.mode);
    final fan = _daikinFan(state.fan);
    final swing = state.swing == AcSwing.auto ? 0x0F : 0x00;

    final frame = <int>[
      0x11, 0xDA, 0x27, 0x00, 0x00,
      ((mode << 4) | 0x08 | (power ? 1 : 0)) & 0xFF,
      (temp * 2) & 0xFF,
      0x00,
      ((fan << 4) | swing) & 0xFF,
      0x00,
      0x00,
      0x06,
      0x60,
      0x00,
      0x00,
      0xC0,
      0x00,
      0x00,
      0x00,
    ];
    frame[18] = AcIrEncoder.sumChecksum(frame);
    return frame;
  }

  @override
  IrSignal encode(AcDeviceState state, {bool? powerOverride}) {
    final frame = buildFrame(state, powerOverride: powerOverride);
    return IrSignal.raw(frequency: 38000, pattern: _encodeDaikinFrames([frame]));
  }
}

/// Daikin 216-bit (27-byte, 2-frame: 8B + 19B).
class Daikin216Encoder extends AcIrEncoder {
  @override
  String get id => 'daikin_216';

  @override
  AcBrand get brand => AcBrand.daikin;

  @override
  String get displayName => '大金 Daikin 216-bit (27字节旗舰款)';

  @override
  int get minTemp => 18;

  @override
  int get maxTemp => 32;

  List<List<int>> buildFrames(AcDeviceState state, {bool? powerOverride}) {
    final power = powerOverride ?? state.isPowerOn;
    final temp = state.temp.clamp(minTemp, maxTemp);
    final mode = _daikinMode(state.mode);
    final fan = _daikinFan(state.fan);
    final swing = state.swing == AcSwing.auto ? 0x0F : 0x00;

    final frame1 = <int>[0x11, 0xDA, 0x27, 0x00, 0xC5, 0x00, 0x00, 0x00];
    frame1[7] = AcIrEncoder.sumChecksum(frame1);

    final frame2 = <int>[
      0x11, 0xDA, 0x27, 0x00, 0x00,
      ((mode << 4) | 0x08 | (power ? 1 : 0)) & 0xFF,
      (temp * 2) & 0xFF,
      0x00,
      ((fan << 4) | swing) & 0xFF,
      0x00,
      0x00,
      0x06,
      0x60,
      0x00,
      0x00,
      0xC1,
      0x00,
      0x00,
      0x00,
    ];
    frame2[18] = AcIrEncoder.sumChecksum(frame2);

    return [frame1, frame2];
  }

  @override
  IrSignal encode(AcDeviceState state, {bool? powerOverride}) {
    final frames = buildFrames(state, powerOverride: powerOverride);
    return IrSignal.raw(frequency: 38000, pattern: _encodeDaikinFrames(frames));
  }
}
