import '../../models/remote_model.dart';
import 'ac_ir_encoder.dart';

class PanasonicProtocol {
  /// Build the 19-byte Panasonic AC frame with trailing sum checksum.
  static List<int> buildFrame({
    required bool power,
    required int modeId, // 0: Cool, 1: Heat, 2: Fan, 3: Dry, 4: Auto
    required int temp,
    required int fanIndex, // 0: Speed 1, 1: Speed 2, 2: Speed 3, 3: Auto
    required AcSwing swing,
  }) {
    // 1. Mode mapping
    int modeNibble;
    switch (modeId) {
      case 0:
        modeNibble = 0x3; // Cool
        break;
      case 1:
        modeNibble = 0x4; // Heat
        break;
      case 2:
        modeNibble = 0x0; // Fan
        break;
      case 3:
        modeNibble = 0x2; // Dry
        break;
      case 4:
        modeNibble = 0x1; // Auto
        break;
      default:
        modeNibble = 0x3;
    }

    // 2. Power bit in Byte 5
    final powerBit = power ? 1 : 0;
    final byte5 = (modeNibble << 4) | 0x08 | powerBit;

    // 3. Temp in Byte 6 (Fan mode is fixed to 0xE0; Cool, Heat, Dry, Auto use temp * 2)
    final int byte6 = (modeId == 2) ? 0xE0 : ((temp.clamp(16, 30)) * 2) & 0xFF;

    // 4. Fan nibble in Byte 8
    int fanNibble;
    switch (fanIndex) {
      case 0:
        fanNibble = 0x3; // Speed 1 (Low)
        break;
      case 1:
        fanNibble = 0x5; // Speed 2 (Med)
        break;
      case 2:
        fanNibble = 0x7; // Speed 3 (High)
        break;
      case 3:
      default:
        fanNibble = 0xA; // Auto Fan
        break;
    }

    // 5. Swing nibble in Byte 8
    final swingNibble = swing.value & 0x0F;
    final byte8 = (fanNibble << 4) | swingNibble;

    // 6. Build 19-byte frame
    final List<int> frame = [
      0x02, 0x20, 0xE0, 0x04, 0x00,
      byte5,
      byte6,
      0x80,
      byte8,
      0x00, 0x00, 0x0E, 0xE0, 0x00, 0x00, 0x81, 0x00, 0x00,
      0x00, // Checksum placeholder
    ];

    // Checksum = sum(frame[0..17]) & 0xFF
    frame[18] = AcIrEncoder.sumChecksum(frame);
    return frame;
  }

  /// Generate 19-byte Panasonic AC Pronto Hex code dynamically
  static String buildProntoHex({
    required bool power,
    required int modeId, // 0: Cool, 1: Heat, 2: Fan, 3: Dry, 4: Auto
    required int temp,
    required int fanIndex, // 0: Speed 1, 1: Speed 2, 2: Speed 3, 3: Auto
    required AcSwing swing,
  }) {
    final frame = buildFrame(
      power: power,
      modeId: modeId,
      temp: temp,
      fanIndex: fanIndex,
      swing: swing,
    );

    // 7. Modulate into Pronto Hex format
    // Carrier: 0073 (38kHz)
    // Burst pairs: 009A (154 pairs: 1 header + 19 * 8 bits + 1 stop)
    final StringBuffer buffer = StringBuffer();
    buffer.write('0000 0073 0000 009A 007E 0040');

    for (final b in frame) {
      for (int bitIdx = 0; bitIdx < 8; bitIdx++) {
        final bit = (b >> bitIdx) & 1;
        if (bit == 0) {
          buffer.write(' 0010 0010');
        } else {
          buffer.write(' 0010 0030');
        }
      }
    }

    // Lead-out
    buffer.write(' 0010 0ADB');
    return buffer.toString();
  }
}

/// Panasonic 19-byte dynamic Pronto encoder (keeps remote_10 ID).
class Panasonic19ByteEncoder extends AcIrEncoder {
  @override
  String get id => 'remote_10';

  @override
  AcBrand get brand => AcBrand.panasonic;

  @override
  String get displayName => '松下 Panasonic #10 (19字节纯代码 ★)';

  @override
  bool get supportsTempInFanMode => false;

  @override
  List<AcSwing> get supportedSwings => AcSwing.values;

  List<int> buildFrame(AcDeviceState state, {bool? powerOverride}) {
    return PanasonicProtocol.buildFrame(
      power: powerOverride ?? state.isPowerOn,
      modeId: state.mode.id,
      temp: state.temp,
      fanIndex: state.fan,
      swing: state.swing,
    );
  }

  @override
  IrSignal encode(AcDeviceState state, {bool? powerOverride}) {
    final pronto = PanasonicProtocol.buildProntoHex(
      power: powerOverride ?? state.isPowerOn,
      modeId: state.mode.id,
      temp: state.temp,
      fanIndex: state.fan,
      swing: state.swing,
    );
    return IrSignal.pronto(pronto);
  }
}

/// Panasonic 27-byte dual-frame (8-byte header + 10ms gap + 19-byte state frame).
class Panasonic27ByteEncoder extends AcIrEncoder {
  static const int _hdrMark = 3456;
  static const int _hdrSpace = 1728;
  static const int _bitMark = 432;
  static const int _oneSpace = 1296;
  static const int _zeroSpace = 432;
  static const int _interFrameGapUs = 10000;

  @override
  String get id => 'panasonic_27b';

  @override
  AcBrand get brand => AcBrand.panasonic;

  @override
  String get displayName => '松下 Panasonic 27字节双帧 (新款变频)';

  @override
  bool get supportsTempInFanMode => false;

  @override
  List<AcSwing> get supportedSwings => AcSwing.values;

  List<List<int>> buildFrames(AcDeviceState state, {bool? powerOverride}) {
    final frame1 = <int>[0x02, 0x20, 0xE0, 0x04, 0x00, 0x00, 0x00, 0x06];
    final frame2 = PanasonicProtocol.buildFrame(
      power: powerOverride ?? state.isPowerOn,
      modeId: state.mode.id,
      temp: state.temp,
      fanIndex: state.fan,
      swing: state.swing,
    );
    return [frame1, frame2];
  }

  @override
  IrSignal encode(AcDeviceState state, {bool? powerOverride}) {
    final frames = buildFrames(state, powerOverride: powerOverride);
    final pulses = <int>[];
    for (int i = 0; i < frames.length; i++) {
      pulses.add(_hdrMark);
      pulses.add(_hdrSpace);
      AcIrEncoder.appendBytesLsb(
        pulses,
        frames[i],
        bitMark: _bitMark,
        oneSpace: _oneSpace,
        zeroSpace: _zeroSpace,
      );
      pulses.add(_bitMark);
      pulses.add(i == 0 ? _interFrameGapUs : 35000);
    }
    return IrSignal.raw(frequency: 38000, pattern: AcIrEncoder.ensureEvenPattern(pulses));
  }
}

/// Panasonic / National 32-bit classic encoder (4-byte frame).
class Panasonic32BitEncoder extends AcIrEncoder {
  static const int _hdrMark = 3500;
  static const int _hdrSpace = 1750;
  static const int _bitMark = 435;
  static const int _oneSpace = 1300;
  static const int _zeroSpace = 435;

  @override
  String get id => 'panasonic_32b';

  @override
  AcBrand get brand => AcBrand.panasonic;

  @override
  String get displayName => '松下 / National 32-bit (经典老款)';

  @override
  bool get supportsSwing => false;

  List<int> buildFrame(AcDeviceState state, {bool? powerOverride}) {
    final power = powerOverride ?? state.isPowerOn;
    final temp = state.temp.clamp(minTemp, maxTemp);
    final mode = switch (state.mode) {
      AcMode.auto => 0x0,
      AcMode.dry => 0x2,
      AcMode.cool => 0x3,
      AcMode.heat => 0x4,
      AcMode.fan => 0x6,
    };
    final fan = switch (state.fan) {
      0 => 0x2,
      1 => 0x4,
      2 => 0x6,
      _ => 0x0,
    };
    final byte0 = 0x40;
    final byte1 = ((power ? 0x10 : 0x00) | (mode & 0x07)) & 0xFF;
    final byte2 = (((temp - 16) & 0x0F) | ((fan & 0x07) << 4)) & 0xFF;
    final frame = <int>[byte0, byte1, byte2, 0x00];
    frame[3] = AcIrEncoder.sumChecksum(frame);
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
