enum AcSwing {
  auto('自动摆风', 0xF),
  up('上风向', 0x1),
  mid('居中风向', 0x3),
  down('下风向', 0x5);

  final String label;
  final int value;
  const AcSwing(this.label, this.value);
}

class PanasonicProtocol {
  /// Generate 19-byte Panasonic AC Pronto Hex code dynamically
  static String buildProntoHex({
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
    int sum = 0;
    for (int i = 0; i < 18; i++) {
      sum += frame[i];
    }
    frame[18] = sum & 0xFF;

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
