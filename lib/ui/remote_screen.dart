import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/remote_model.dart';
import '../services/ir_service.dart';
import '../services/remote_repository.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../services/monetization_service.dart';
import 'upgrade_pro_dialog.dart';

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

  Future<void> _sendCurrentIr({
    IrSignal? overrideSignal,
    String? actionName,
    String? actionKey,
    bool? powerOverride,
  }) async {
    HapticFeedback.lightImpact();
    _flashIrIndicator();
    MonetizationService().showInterstitialAdIfAppropriate();

    final signal = overrideSignal ?? repo.getCurrentIrSignal(
      powerOverride: powerOverride,
      actionKey: actionKey,
    );

    if (signal == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('未找到当前状态对应的红外编码'),
            duration: Duration(seconds: 1),
          ),
        );
      }
      return;
    }

    try {
      if (signal.kind == IrSignalKind.pronto) {
        if (signal.prontoHex == null || signal.prontoHex!.isEmpty) {
          throw Exception('Pronto Hex 编码为空');
        }
        await IrService.transmitPronto(signal.prontoHex!);
      } else {
        await IrService.transmitRaw(
          frequency: signal.frequency,
          mainframe: signal.mainframe,
          pattern: signal.pattern,
        );
      }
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
    await _sendCurrentIr(
      powerOverride: newPower,
      actionName: newPower ? '开机' : '关机',
    );
    setState(() {});
  }

  Future<void> _changeTemp(int delta) async {
    if (!repo.isPowerOn) return;

    if (repo.currentMode == AcMode.fan && repo.currentBrand == AcBrand.panasonic) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('送风模式仅吹风，无压缩机温控'),
          duration: Duration(milliseconds: 800),
        ),
      );
      return;
    }

    final newTemp = repo.currentTemp + delta;
    if (newTemp < repo.minTemp || newTemp > repo.maxTemp) return;

    await repo.setTemp(newTemp);
    setState(() {});
    await _sendCurrentIr(actionName: '设定温度 $newTemp°C');
  }

  Future<void> _cycleMode() async {
    if (!repo.isPowerOn) return;

    List<AcMode> availableModes;
    if (repo.currentBrand == AcBrand.mitsubishi) {
      final mRemote = repo.currentMitsubishiRemote;
      if (mRemote != null && !mRemote.modes.contains('H') && mRemote.modes.contains('C')) {
        availableModes = [AcMode.cool];
      } else {
        availableModes = [AcMode.cool, AcMode.heat];
      }
    } else {
      availableModes = AcMode.values;
    }

    final currentIndex = availableModes.indexOf(repo.currentMode);
    final nextMode = availableModes[(currentIndex + 1) % availableModes.length];

    await repo.setMode(nextMode);
    setState(() {});
    await _sendCurrentIr(actionName: '切换模式 ${nextMode.labelZh}');
  }

  Future<void> _cycleFan() async {
    if (!repo.isPowerOn) return;

    final maxFans = repo.availableFanCount;
    final nextFan = (repo.currentFan + 1) % maxFans;

    await repo.setFan(nextFan);
    setState(() {});

    if (repo.isDiscreteModel) {
      final sig = repo.getDiscreteFanSignal(nextFan);
      await _sendCurrentIr(overrideSignal: sig, actionName: '风速档位 ${_getFanLabel(nextFan)}');
    } else {
      await _sendCurrentIr(actionName: '风速档位 ${_getFanLabel(nextFan)}');
    }
  }

  Future<void> _cycleSwing() async {
    if (!repo.isPowerOn) return;

    if (!repo.supportsSwing) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('当前型号不支持扫风控制'),
          duration: Duration(milliseconds: 800),
        ),
      );
      return;
    }

    if (repo.currentBrand == AcBrand.mitsubishi) {
      // Toggle between Auto Swing and Fixed
      final nextSwing = repo.currentSwing == AcSwing.auto ? AcSwing.mid : AcSwing.auto;
      await repo.setSwing(nextSwing);
      setState(() {});
      await _sendCurrentIr(actionName: nextSwing == AcSwing.auto ? '扫风 开启' : '扫风 固定');
    } else {
      final swings = AcSwing.values;
      final currentIndex = swings.indexOf(repo.currentSwing);
      final nextSwing = swings[(currentIndex + 1) % swings.length];
      await repo.setSwing(nextSwing);
      setState(() {});
      await _sendCurrentIr(actionName: '扇叶风向 ${nextSwing.label}');
    }
  }

  String _getFanLabel(int fan) {
    if (fan == 3) return '自动 Auto';
    return '${fan + 1}档';
  }

  String _getSwingLabel() {
    if (!repo.supportsSwing) return '固定';
    if (repo.currentBrand == AcBrand.mitsubishi) {
      return repo.currentSwing == AcSwing.auto ? '扫风 开' : '固定 关';
    }
    return repo.currentSwing.label;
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

  void _switchBrand(AcBrand brand) async {
    if (brand == repo.currentBrand) return;

    HapticFeedback.mediumImpact();
    MonetizationService().showInterstitialAdIfAppropriate(force: true);
    await repo.selectBrand(brand);
    setState(() {});

    final state = repo.currentState;
    final statusText = state.isPowerOn
        ? '已开机 · ${state.temp}°C · ${state.mode.labelZh}'
        : '待机关机中';

    if (mounted) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(brand.icon, color: Colors.white, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '已切换至：${brand.label}（${repo.currentRoom}）\n状态：$statusText',
                  style: const TextStyle(fontSize: 13, height: 1.3),
                ),
              ),
            ],
          ),
          backgroundColor: brand.brandColor.withAlpha(220),
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
    }
  }

  void _showRoomEditDialog() {
    final controller = TextEditingController(text: repo.currentRoom);
    final quickRooms = ['客厅', '主卧', '次卧', '书房', '儿童房', '办公室'];

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.edit_location_alt_rounded, color: repo.currentBrand.brandColor),
            const SizedBox(width: 8),
            Text('设置【${repo.currentBrand.label}】位置'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '为本台空调自定义房间名称，方便直观辨认：',
              style: TextStyle(fontSize: 13, color: Colors.grey),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              maxLength: 12,
              decoration: const InputDecoration(
                labelText: '房间/空调别名',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            const Text('常用标签：', style: TextStyle(fontSize: 12, color: Colors.grey)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: quickRooms.map((room) {
                return ActionChip(
                  label: Text(room, style: const TextStyle(fontSize: 12)),
                  padding: EdgeInsets.zero,
                  visualDensity: VisualDensity.compact,
                  onPressed: () {
                    controller.text = room;
                  },
                );
              }).toList(),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () async {
              final newName = controller.text.trim();
              if (newName.isNotEmpty) {
                await repo.setRoomName(newName);
                setState(() {});
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('保存'),
          ),
        ],
      ),
    );
  }

  void _showInfoDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.air_rounded, color: Colors.blueAccent),
            SizedBox(width: 8),
            Text('关于空调遥控器'),
          ],
        ),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '❄️ 专业空调红外控制 · 硬件直驱',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 12),
            Text('• 独立空调状态管理：松下与三菱遥控器状态完全独立记忆，互不干扰。'),
            Text('• 直观状态辨识：顶部品牌卡片与 LCD 屏实时显示各台空调的开/关状态与温度。'),
            Text('• 支持多品牌：松下 (Panasonic) 10款型号、三菱 (Mitsubishi) 21款型号。'),
            Text('• 深度协议：支持制冷、制热、除湿、送风、风速调节、自动扫风与定时。'),
            Text('• 硬件直驱：直接调用 Android 底层 ConsumerIrManager 原生发射红外脉冲。'),
            SizedBox(height: 12),
            Text(
              '支持机型：小米、红米、Realme、OPPO、Vivo 等自带红外发射孔的 Android 手机。',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              UpgradeProDialog.show(context);
            },
            child: const Text('Pro / 去广告', style: TextStyle(color: Colors.amber, fontWeight: FontWeight.bold)),
          ),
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
          // Hardware status chip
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
          ListenableBuilder(
            listenable: MonetizationService(),
            builder: (context, _) {
              final isPro = MonetizationService().isPro;
              return IconButton(
                icon: Icon(
                  Icons.workspace_premium_rounded,
                  color: isPro ? Colors.amber : Colors.blueAccent,
                ),
                onPressed: () => UpgradeProDialog.show(context),
                tooltip: isPro ? 'Pro 终身尊享版 (去广告)' : '升级 Pro 终身版 / 去除广告',
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
          child: Column(
            children: [
              // 1. Dual-Remote Brand Selector with live status cards
              _buildBrandSelector(isDark),
              const SizedBox(height: 12),

              // 2. Active Model Dropdown Card
              _buildModelSelector(isDark),
              const SizedBox(height: 16),

              // 3. LCD Digital Display (with Active Remote Banner)
              _buildLcdDisplay(isDark),
              const SizedBox(height: 20),

              // 4. Main Remote Keypad
              _buildControlPad(isDark),
              const SizedBox(height: 20),

              // 5. Quick Presets
              _buildQuickPresets(isDark),
              const SizedBox(height: 16),

              // 6. Clean footer
              Text(
                '空调红外遥控器 · 支持松下/三菱系列',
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
      bottomNavigationBar: ListenableBuilder(
        listenable: MonetizationService(),
        builder: (context, _) {
          final monetization = MonetizationService();
          if (monetization.isPro ||
              !monetization.isBannerLoaded ||
              monetization.bannerAd == null) {
            return const SizedBox.shrink();
          }
          return SafeArea(
            top: false,
            child: Container(
              color: isDark ? const Color(0xFF1E222B) : Colors.white,
              width: monetization.bannerAd!.size.width.toDouble(),
              height: monetization.bannerAd!.size.height.toDouble(),
              alignment: Alignment.center,
              child: AdWidget(ad: monetization.bannerAd!),
            ),
          );
        },
      ),
    );
  }

  /// Two prominent remote cards showing brand, room alias, and current running status
  Widget _buildBrandSelector(bool isDark) {
    return Row(
      children: AcBrand.values.map((brand) {
        final isSelected = repo.currentBrand == brand;
        final state = repo.getStateFor(brand);
        final isBrandOn = state.isPowerOn;
        final roomName = state.customRoom.isNotEmpty ? state.customRoom : brand.defaultRoomName;

        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4.0),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => _switchBrand(brand),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeInOut,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: isSelected
                      ? (isDark ? const Color(0xFF222938) : Colors.white)
                      : (isDark ? const Color(0xFF181B22) : const Color(0xFFE8ECF2)),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isSelected
                        ? brand.brandColor
                        : (isDark ? Colors.white12 : Colors.black12),
                    width: isSelected ? 2.0 : 1.0,
                  ),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: brand.brandColor.withAlpha(isDark ? 80 : 40),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ]
                      : null,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Top row: Brand Icon & Name
                    Row(
                      children: [
                        Icon(
                          brand.icon,
                          size: 16,
                          color: isSelected ? brand.brandColor : (isDark ? Colors.white54 : Colors.black54),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            brand.label.split(' ')[0], // 松下 or 三菱
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                              color: isSelected
                                  ? (isDark ? Colors.white : Colors.black87)
                                  : (isDark ? Colors.white60 : Colors.black54),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (isSelected)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                            decoration: BoxDecoration(
                              color: brand.brandColor.withAlpha(40),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '当前控制',
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                                color: brand.brandColor,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),

                    // Room alias
                    Text(
                      roomName,
                      style: TextStyle(
                        fontSize: 11,
                        color: isDark ? Colors.white38 : Colors.black45,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),

                    const SizedBox(height: 8),

                    // Live Status Pill on the tab
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: isBrandOn
                            ? (isDark ? Colors.green.withAlpha(45) : Colors.green.withAlpha(30))
                            : (isDark ? Colors.white.withAlpha(12) : Colors.black.withAlpha(10)),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isBrandOn ? Colors.greenAccent : Colors.grey,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            isBrandOn ? '开机 · ${state.temp}°C' : '关机待机',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: isBrandOn
                                  ? (isDark ? Colors.greenAccent : Colors.green[800])
                                  : (isDark ? Colors.white38 : Colors.black45),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildModelSelector(bool isDark) {
    final isPanasonic = repo.currentBrand == AcBrand.panasonic;
    final items = isPanasonic
        ? repo.panasonicRemotes.keys.map((id) {
            final isTen = id == 'remote_10';
            final r = repo.panasonicRemotes[id];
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
          }).toList()
        : repo.mitsubishiRemotes.keys.map((id) {
            final r = repo.mitsubishiRemotes[id];
            final isDisc = r?.isDiscrete ?? false;
            return DropdownMenuItem<String>(
              value: id,
              child: Text(
                '${r?.displayName ?? id}${isDisc ? ' (独立键模式)' : ''}',
                style: const TextStyle(fontSize: 13),
              ),
            );
          }).toList();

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
          Icon(Icons.settings_remote_rounded, size: 20, color: repo.currentBrand.brandColor),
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
                items: items,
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
    final isTempDisabled = mode == AcMode.fan && repo.currentBrand == AcBrand.panasonic;
    final brand = repo.currentBrand;
    final isPanasonic = brand == AcBrand.panasonic;

    // Subtle distinct LCD palettes per brand
    final gradientColors = isDark
        ? (isPanasonic
            ? [const Color(0xFF182230), const Color(0xFF101722)]
            : [const Color(0xFF241C22), const Color(0xFF181216)])
        : (isPanasonic
            ? [const Color(0xFFE5F1EB), const Color(0xFFD6E7DE)]
            : [const Color(0xFFECEFF5), const Color(0xFFDDE3EC)]);

    final borderColor = isDark
        ? (isPanasonic ? const Color(0xFF2C394A) : const Color(0xFF4A2A35))
        : (isPanasonic ? const Color(0xFFC4DCD0) : const Color(0xFFD0D7E5));

    final digitColor = isDark
        ? (isPanasonic ? const Color(0xFFC8E6C9) : const Color(0xFFECEFF4))
        : (isPanasonic ? const Color(0xFF1B3B2B) : const Color(0xFF1F2937));

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradientColors,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: borderColor, width: 2),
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
          // Row 1: Active Brand & Room Tag (Clickable to edit) + Power Status + IR Indicator
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Active Aircon Badge
              InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: _showRoomEditDialog,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: brand.brandColor.withAlpha(isDark ? 50 : 25),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: brand.brandColor.withAlpha(80),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(brand.icon, size: 14, color: brand.brandColor),
                      const SizedBox(width: 5),
                      Text(
                        '${brand.label.split(' ')[0]} · ${repo.currentRoom}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: isDark ? Colors.white : brand.brandColor,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.edit_rounded,
                        size: 11,
                        color: isDark ? Colors.white38 : brand.brandColor.withAlpha(120),
                      ),
                    ],
                  ),
                ),
              ),

              // Right side: Power State & Transmit LED
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Power badge
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: isPowerOn
                          ? Colors.green.withAlpha(isDark ? 60 : 35)
                          : Colors.grey.withAlpha(isDark ? 60 : 35),
                      borderRadius: BorderRadius.circular(16),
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
                        const SizedBox(width: 5),
                        Text(
                          isPowerOn ? '运行中 ON' : '待关机 OFF',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: isPowerOn
                                ? (isDark ? Colors.greenAccent : Colors.green[800])
                                : Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),

                  // Transmit pulse LED
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                    decoration: BoxDecoration(
                      color: _isTransmitting ? Colors.redAccent : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.sensors_rounded,
                          size: 15,
                          color: _isTransmitting
                              ? Colors.white
                              : (isDark ? Colors.white24 : Colors.black26),
                        ),
                        const SizedBox(width: 2),
                        Text(
                          'IR',
                          style: TextStyle(
                            fontSize: 10,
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
            ],
          ),

          const SizedBox(height: 12),

          // Row 2: Large Temperature Digits
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: Column(
              key: ValueKey('${brand.id}_${isPowerOn}_${repo.currentTemp}'),
              children: [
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
                        fontSize: 68,
                        fontWeight: FontWeight.w900,
                        color: digitColor,
                        letterSpacing: -2,
                      ),
                    ),
                    if (isPowerOn && !isTempDisabled)
                      Padding(
                        padding: const EdgeInsets.only(top: 12.0, left: 4.0),
                        child: Text(
                          '°C',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: isDark ? const Color(0xFFA5D6A7) : const Color(0xFF2E5A44),
                          ),
                        ),
                      ),
                  ],
                ),
                if (!isPowerOn)
                  Text(
                    '当前空调已关机 · 点击下方电源键开启',
                    style: TextStyle(
                      fontSize: 11,
                      color: isDark ? Colors.white38 : Colors.black38,
                    ),
                  ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // Row 3: Mode, Fan Level, Swing Indicators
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
                label: isPowerOn ? _getSwingLabel() : '关机',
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
            repo.isPowerOn
                ? '【${repo.currentBrand.label.split(' ')[0]}】运行中 · 点击关机'
                : '【${repo.currentBrand.label.split(' ')[0]}】待机中 · 点击开机',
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
                color: repo.supportsSwing ? Colors.cyanAccent : Colors.grey,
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
    final isPanasonic = repo.currentBrand == AcBrand.panasonic;
    final mRemote = repo.currentMitsubishiRemote;
    final supportsHeat = isPanasonic || (mRemote != null && mRemote.modes.contains('H'));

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
          Text(
            '【${repo.currentBrand.label.split(' ')[0]}】常用一键直达',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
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
              if (supportsHeat)
                ActionChip(
                  avatar: const Icon(Icons.wb_sunny, size: 14, color: Colors.orangeAccent),
                  label: const Text('22°C 暖房制热'),
                  onPressed: () => _applyPreset(AcMode.heat, 22, 1),
                ),
              if (isPanasonic)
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

