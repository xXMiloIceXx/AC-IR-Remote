import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/remote_model.dart';
import '../services/ir_service.dart';
import '../services/panasonic_protocol.dart';
import '../services/remote_repository.dart';

class RemoteScreen extends StatefulWidget {
  final RemoteRepository repository;

  const RemoteScreen({super.key, required this.repository});

  @override
  State<RemoteScreen> createState() => _RemoteScreenState();
}

class _RemoteScreenState extends State<RemoteScreen> {
  bool _hasIrHardware = false;
  bool _isTransmitting = false;
  Timer? _transmitTimer;

  RemoteRepository get repo => widget.repository;

  @override
  void initState() {
    super.initState();
    _checkIrHardware();
  }

  Future<void> _checkIrHardware() async {
    final hasIr = await IrService.hasIrEmitter();
    if (mounted) {
      setState(() {
        _hasIrHardware = hasIr;
      });
    }
  }

  void _flashIrIndicator() {
    _transmitTimer?.cancel();
    setState(() {
      _isTransmitting = true;
    });
    _transmitTimer = Timer(const Duration(milliseconds: 300), () {
      if (mounted) {
        setState(() {
          _isTransmitting = false;
        });
      }
    });
  }

  Future<void> _sendCurrentIr({String? overrideCode, String? actionName}) async {
    HapticFeedback.lightImpact();
    _flashIrIndicator();

    final code = overrideCode ?? repo.getCurrentIrCode();
    if (code == null || code.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('未找到当前状态对应的红外编码'),
          duration: Duration(seconds: 1),
        ),
      );
      return;
    }

    try {
      await IrService.transmitPronto(code);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('红外发射失败: $e'),
            backgroundColor: Colors.redAccent,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  Future<void> _togglePower() async {
    final newPower = !repo.isPowerOn;
    await repo.setPower(newPower);
    final remote = repo.currentRemote;

    final code = newPower ? remote?.powerOn : remote?.powerOff;
    await _sendCurrentIr(overrideCode: code, actionName: newPower ? '开机' : '关机');
    setState(() {});
  }

  Future<void> _changeTemp(int delta) async {
    if (!repo.isPowerOn) return;

    // Only purely fan mode has no compressor temperature control
    if (repo.currentMode == AcMode.fan) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('送风模式仅吹风，无压缩机温控'),
          duration: Duration(milliseconds: 800),
        ),
      );
      return;
    }

    final newTemp = repo.currentTemp + delta;
    final maxTemp = repo.currentRemote?.maxTemp ?? 30;
    if (newTemp < 16 || newTemp > maxTemp) return;

    await repo.setTemp(newTemp);
    setState(() {});
    await _sendCurrentIr(actionName: '设定温度 $newTemp°C');
  }

  Future<void> _cycleMode() async {
    if (!repo.isPowerOn) return;
    final modes = AcMode.values;
    final currentIndex = modes.indexOf(repo.currentMode);
    final nextMode = modes[(currentIndex + 1) % modes.length];

    await repo.setMode(nextMode);
    setState(() {});
    await _sendCurrentIr(actionName: '切换模式 ${nextMode.labelZh}');
  }

  Future<void> _cycleFan() async {
    if (!repo.isPowerOn) return;

    // Remote 10 supports 4 speeds: Speed 1, 2, 3, Auto
    final maxFans = repo.currentRemoteId == 'remote_10' ? 4 : (repo.currentRemote?.fanSpeeds ?? 3);
    final nextFan = (repo.currentFan + 1) % maxFans;

    await repo.setFan(nextFan);
    setState(() {});
    await _sendCurrentIr(actionName: '风速档位 ${_getFanLabel(nextFan)}');
  }

  Future<void> _cycleSwing() async {
    if (!repo.isPowerOn) return;
    final swings = AcSwing.values;
    final currentIndex = swings.indexOf(repo.currentSwing);
    final nextSwing = swings[(currentIndex + 1) % swings.length];

    await repo.setSwing(nextSwing);
    setState(() {});
    await _sendCurrentIr(actionName: '扇叶风向 ${nextSwing.label}');
  }

  String _getFanLabel(int fan) {
    if (fan == 3) return '自动 Auto';
    return '${fan + 1}档';
  }

  Future<void> _applyPreset(AcMode mode, int temp, int fan) async {
    if (!repo.isPowerOn) {
      await repo.setPower(true);
    }
    await repo.setMode(mode);
    await repo.setTemp(temp);
    await repo.setFan(fan);
    setState(() {});
    await _sendCurrentIr(actionName: '快捷场景设定');
  }

  void _showInfoDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.eco_rounded, color: Colors.green),
            SizedBox(width: 8),
            Text('关于此纯净遥控器'),
          ],
        ),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '🌿 零广告 · 零网络请求 · 专注本地红外',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 12),
            Text('• 当前深度支持：松下（Panasonic）全系空调（默认型号 #10）。'),
            Text('• 全功能支持：制冷、制热、除湿（支持调温）、自动、送风。'),
            Text('• 高级调节：支持 1-3 档与 Auto 自动风速，支持自动摆风与上下风向调节。'),
            Text('• 硬件直驱：直接调用 Android 底层 ConsumerIrManager 原生发射。'),
            SizedBox(height: 12),
            Text(
              '开源协议：MIT\n支持机型：小米、红米、Realme、OPPO、Vivo 等自带红外发射孔的 Android 手机。',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('我知道了'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF121418) : const Color(0xFFF3F5F9),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        title: const Text(
          'AC Remote',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        actions: [
          // Hardware status pill
          Padding(
            padding: const EdgeInsets.only(right: 8.0),
            child: Chip(
              avatar: Icon(
                _hasIrHardware ? Icons.check_circle : Icons.warning_amber_rounded,
                color: _hasIrHardware ? Colors.green : Colors.orange,
                size: 16,
              ),
              label: Text(
                _hasIrHardware ? '红外就绪' : '未检测到红外',
                style: const TextStyle(fontSize: 11),
              ),
              backgroundColor: _hasIrHardware
                  ? Colors.green.withAlpha(30)
                  : Colors.orange.withAlpha(30),
              visualDensity: VisualDensity.compact,
            ),
          ),
          IconButton(
            icon: const Icon(Icons.info_outline_rounded),
            onPressed: _showInfoDialog,
            tooltip: '关于与开源说明',
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Column(
            children: [
              // 1. Model Selector Dropdown Card
              _buildModelSelector(isDark),
              const SizedBox(height: 16),

              // 2. LCD Digital Display
              _buildLcdDisplay(isDark),
              const SizedBox(height: 20),

              // 3. Main Remote Keypad
              _buildControlPad(isDark),
              const SizedBox(height: 20),

              // 4. Quick Presets
              _buildQuickPresets(isDark),
              const SizedBox(height: 16),

              // 5. Clean footer
              Text(
                '纯净开源 · 零广告 · 零隐私收集',
                style: TextStyle(
                  fontSize: 12,
                  color: isDark ? Colors.white38 : Colors.black38,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildModelSelector(bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E222A) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(isDark ? 50 : 15),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          const Icon(Icons.settings_remote_rounded, size: 20, color: Colors.blueAccent),
          const SizedBox(width: 10),
          const Text(
            '遥控型号：',
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: repo.currentRemoteId,
                isExpanded: true,
                icon: const Icon(Icons.arrow_drop_down_rounded),
                items: repo.remotes.keys.map((id) {
                  final isTen = id == 'remote_10';
                  final r = repo.remotes[id];
                  return DropdownMenuItem<String>(
                    value: id,
                    child: Text(
                      '${r?.displayName ?? id}${isTen ? ' ★ (完整支持)' : ''}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: isTen ? FontWeight.bold : FontWeight.normal,
                        color: isTen ? Colors.blueAccent : null,
                      ),
                    ),
                  );
                }).toList(),
                onChanged: (newId) {
                  if (newId != null) {
                    setState(() {
                      repo.selectRemote(newId);
                    });
                  }
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLcdDisplay(bool isDark) {
    final isPowerOn = repo.isPowerOn;
    final mode = repo.currentMode;
    // Only pure fan mode doesn't have temperature setting
    final isTempDisabled = mode == AcMode.fan;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [const Color(0xFF1C242F), const Color(0xFF131921)]
              : [const Color(0xFFE5F1EB), const Color(0xFFD6E7DE)],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isDark ? const Color(0xFF2C394A) : const Color(0xFFC4DCD0),
          width: 2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(isDark ? 80 : 20),
            blurRadius: 15,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          // Top row: Power state & IR Pulse indicator
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Power badge
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isPowerOn
                      ? Colors.green.withAlpha(isDark ? 60 : 40)
                      : Colors.grey.withAlpha(isDark ? 60 : 40),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isPowerOn ? Colors.greenAccent : Colors.grey,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      isPowerOn ? '运行中 ON' : '待机关机 OFF',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: isPowerOn
                            ? (isDark ? Colors.greenAccent : Colors.green[800])
                            : Colors.grey,
                      ),
                    ),
                  ],
                ),
              ),

              // Transmit pulse LED
              AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: _isTransmitting
                      ? Colors.redAccent
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.sensors_rounded,
                      size: 16,
                      color: _isTransmitting
                          ? Colors.white
                          : (isDark ? Colors.white24 : Colors.black26),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'IR',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: _isTransmitting
                            ? Colors.white
                            : (isDark ? Colors.white24 : Colors.black26),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // Middle: Temperature and Unit
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                !isPowerOn
                    ? '--'
                    : isTempDisabled
                        ? '--'
                        : '${repo.currentTemp}',
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 72,
                  fontWeight: FontWeight.w900,
                  color: isDark ? const Color(0xFFC8E6C9) : const Color(0xFF1B3B2B),
                  letterSpacing: -2,
                ),
              ),
              if (isPowerOn && !isTempDisabled)
                Padding(
                  padding: const EdgeInsets.only(top: 14.0, left: 4.0),
                  child: Text(
                    '°C',
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                      color: isDark ? const Color(0xFFA5D6A7) : const Color(0xFF2E5A44),
                    ),
                  ),
                ),
            ],
          ),

          const SizedBox(height: 12),

          // Bottom indicators: Mode, Fan Level, Swing
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              // Mode item
              _buildLcdBadge(
                icon: _getModeIcon(mode),
                label: isPowerOn ? mode.labelZh : '关机',
                isDark: isDark,
              ),

              // Fan level item
              _buildLcdBadge(
                icon: Icons.air_rounded,
                label: isPowerOn ? _getFanLabel(repo.currentFan) : '关机',
                isDark: isDark,
              ),

              // Swing item
              _buildLcdBadge(
                icon: Icons.swap_vert_rounded,
                label: isPowerOn ? repo.currentSwing.label : '关机',
                isDark: isDark,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLcdBadge({
    required IconData icon,
    required String label,
    required bool isDark,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withAlpha(15) : Colors.black.withAlpha(10),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: isDark ? Colors.tealAccent : Colors.teal[800]),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: isDark ? Colors.white70 : const Color(0xFF234B36),
            ),
          ),
        ],
      ),
    );
  }

  IconData _getModeIcon(AcMode mode) {
    switch (mode) {
      case AcMode.cool:
        return Icons.ac_unit_rounded;
      case AcMode.heat:
        return Icons.wb_sunny_rounded;
      case AcMode.fan:
        return Icons.cyclone_rounded;
      case AcMode.dry:
        return Icons.water_drop_rounded;
      case AcMode.auto:
        return Icons.hdr_auto_rounded;
    }
  }

  Widget _buildControlPad(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E222A) : Colors.white,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(isDark ? 60 : 15),
            blurRadius: 20,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          // Row 1: Power Button
          Center(
            child: InkWell(
              onTap: _togglePower,
              borderRadius: BorderRadius.circular(40),
              child: Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: repo.isPowerOn
                        ? [const Color(0xFFFF5252), const Color(0xFFD32F2F)]
                        : [const Color(0xFF4CAF50), const Color(0xFF2E7D32)],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: (repo.isPowerOn ? Colors.red : Colors.green).withAlpha(100),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.power_settings_new_rounded,
                  color: Colors.white,
                  size: 36,
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            repo.isPowerOn ? '电源 (运行中)' : '电源 (待机中)',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: repo.isPowerOn ? Colors.redAccent : Colors.green,
            ),
          ),

          const SizedBox(height: 22),

          // Row 2: Temp + and -
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              // Temp Down
              _buildCircularButton(
                icon: Icons.remove_rounded,
                label: '降温 -',
                color: Colors.blueAccent,
                isDark: isDark,
                onTap: () => _changeTemp(-1),
              ),

              // Temp Up
              _buildCircularButton(
                icon: Icons.add_rounded,
                label: '升温 +',
                color: Colors.deepOrangeAccent,
                isDark: isDark,
                onTap: () => _changeTemp(1),
              ),
            ],
          ),

          const SizedBox(height: 20),

          // Row 3: Mode, Fan, Swing (3 Control Keys)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              // Mode Button
              _buildCircularButton(
                icon: Icons.tune_rounded,
                label: '模式切换',
                color: Colors.purpleAccent,
                isDark: isDark,
                onTap: _cycleMode,
              ),

              // Fan Button
              _buildCircularButton(
                icon: Icons.air_rounded,
                label: '风速调节',
                color: Colors.tealAccent,
                isDark: isDark,
                onTap: _cycleFan,
              ),

              // Swing Button (扇叶摆风)
              _buildCircularButton(
                icon: Icons.swap_vert_rounded,
                label: '扇叶风向',
                color: Colors.cyanAccent,
                isDark: isDark,
                onTap: _cycleSwing,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCircularButton({
    required IconData icon,
    required String label,
    required Color color,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return Column(
      children: [
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(32),
            child: Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isDark ? const Color(0xFF282E3A) : const Color(0xFFEDF1F7),
                border: Border.all(
                  color: isDark ? Colors.white12 : Colors.black12,
                ),
              ),
              child: Icon(icon, color: color, size: 26),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: isDark ? Colors.white70 : Colors.black87,
          ),
        ),
      ],
    );
  }

  Widget _buildQuickPresets(bool isDark) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E222A) : Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '常用一键直达',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ActionChip(
                avatar: const Icon(Icons.ac_unit, size: 14, color: Colors.blueAccent),
                label: const Text('26°C 舒适制冷'),
                onPressed: () => _applyPreset(AcMode.cool, 26, 1),
              ),
              ActionChip(
                avatar: const Icon(Icons.ac_unit, size: 14, color: Colors.cyan),
                label: const Text('24°C 清爽制冷'),
                onPressed: () => _applyPreset(AcMode.cool, 24, 2),
              ),
              ActionChip(
                avatar: const Icon(Icons.wb_sunny, size: 14, color: Colors.orangeAccent),
                label: const Text('22°C 暖房制热'),
                onPressed: () => _applyPreset(AcMode.heat, 22, 1),
              ),
              ActionChip(
                avatar: const Icon(Icons.water_drop, size: 14, color: Colors.teal),
                label: const Text('25°C 舒爽除湿'),
                onPressed: () => _applyPreset(AcMode.dry, 25, 3),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
