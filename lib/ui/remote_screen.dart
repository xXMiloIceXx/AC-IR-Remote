import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../l10n/app_localizations.dart';
import '../models/remote_model.dart';
import '../services/ir_service.dart';
import '../services/monetization_service.dart';
import '../services/remote_repository.dart';
import 'auto_match_dialog.dart';
import 'brand_picker_sheet.dart';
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
  AppStrings get s => AppLocaleController.instance.strings;

  @override
  void initState() {
    super.initState();
    _checkIrHardware();
  }

  @override
  void dispose() {
    _transmitTimer?.cancel();
    super.dispose();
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
    bool? powerOverride,
  }) async {
    HapticFeedback.lightImpact();
    _flashIrIndicator();
    MonetizationService().showInterstitialAdIfAppropriate();

    final signal = overrideSignal ??
        repo.getCurrentIrSignal(
          powerOverride: powerOverride,
        );

    if (signal == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(s.tr('ir_code_missing')),
            duration: const Duration(seconds: 1),
          ),
        );
      }
      return;
    }

    try {
      await IrService.transmit(signal);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(s.tr('ir_send_failed', {'error': '$e'})),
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
    await _sendCurrentIr(powerOverride: newPower);
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _changeTemp(int delta) async {
    if (!repo.isPowerOn) return;

    if (repo.currentMode == AcMode.fan && !repo.supportsTempInFanMode) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(s.tr('fan_no_temp')),
          duration: const Duration(milliseconds: 800),
        ),
      );
      return;
    }

    final newTemp = repo.currentTemp + delta;
    if (newTemp < repo.minTemp || newTemp > repo.maxTemp) return;

    await repo.setTemp(newTemp);
    if (!mounted) return;
    setState(() {});
    await _sendCurrentIr();
  }

  Future<void> _cycleMode() async {
    if (!repo.isPowerOn) return;

    final availableModes = repo.supportedModes;
    final currentIndex = availableModes.indexOf(repo.currentMode);
    final nextMode = availableModes[(currentIndex + 1) % availableModes.length];

    await repo.setMode(nextMode);
    if (!mounted) return;
    setState(() {});
    await _sendCurrentIr();
  }

  Future<void> _cycleFan() async {
    if (!repo.isPowerOn) return;

    final maxFans = repo.availableFanCount;
    final nextFan = (repo.currentFan + 1) % maxFans;

    await repo.setFan(nextFan);
    if (!mounted) return;
    setState(() {});
    await _sendCurrentIr();
  }

  Future<void> _cycleSwing() async {
    if (!repo.isPowerOn) return;

    if (!repo.supportsSwing) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(s.tr('swing_unsupported')),
          duration: const Duration(milliseconds: 800),
        ),
      );
      return;
    }

    final swings = repo.supportedSwings;
    final currentIndex = swings.indexOf(repo.currentSwing);
    final nextSwing = swings[(currentIndex + 1) % swings.length];
    await repo.setSwing(nextSwing);
    if (!mounted) return;
    setState(() {});
    await _sendCurrentIr();
  }

  String _getSwingLabel() {
    if (!repo.supportsSwing) return s.tr('swing_fixed');
    if (repo.supportedSwings.length > 2) {
      return s.swingLabel(repo.currentSwing);
    }
    return repo.currentSwing == AcSwing.auto ? s.tr('swing_on') : s.tr('swing_off');
  }

  String _displayRoom(AcBrand brand) {
    final custom = repo.getStateFor(brand).customRoom;
    return custom.isNotEmpty ? custom : s.defaultRoom(brand);
  }

  Future<void> _applyPreset(AcMode mode, int temp, int fan) async {
    if (!repo.isPowerOn) {
      await repo.setPower(true);
    }
    await repo.setMode(mode);
    await repo.setTemp(temp);
    await repo.setFan(fan);
    if (!mounted) return;
    setState(() {});
    await _sendCurrentIr();
  }

  Future<void> _openBrandPicker() async {
    final picked = await BrandPickerSheet.show(
      context,
      repository: repo,
    );
    if (picked != null && picked != repo.currentBrand) {
      await _switchBrand(picked);
    }
  }

  Future<void> _switchBrand(AcBrand brand) async {
    if (brand == repo.currentBrand) return;

    HapticFeedback.mediumImpact();
    MonetizationService().showInterstitialAdIfAppropriate(force: true);
    await repo.selectBrand(brand);
    if (!mounted) return;
    setState(() {});

    final state = repo.currentState;
    final statusText = state.isPowerOn
        ? s.tr('status_on_detail', {
            'temp': '${state.temp}',
            'mode': s.modeLabel(state.mode),
          })
        : s.tr('status_off_detail');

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
                  s.tr('switched_brand', {
                    'brand': s.brandName(brand),
                    'room': _displayRoom(brand),
                    'status': statusText,
                  }),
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

  Future<void> _showRoomEditDialog() async {
    final controller = TextEditingController(text: _displayRoom(repo.currentBrand));
    final quickRooms = s.quickRooms;

    try {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Row(
            children: [
              Icon(Icons.edit_location_alt_rounded, color: repo.currentBrand.brandColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  s.tr('room_dialog_title', {'brand': s.brandShortName(repo.currentBrand)}),
                  style: const TextStyle(fontSize: 17),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                s.tr('room_dialog_desc'),
                style: const TextStyle(fontSize: 13, color: Colors.grey),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                maxLength: 16,
                decoration: InputDecoration(
                  labelText: s.tr('room_field_label'),
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                s.tr('room_quick_label'),
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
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
              child: Text(s.tr('cancel')),
            ),
            FilledButton(
              onPressed: () async {
                final newName = controller.text.trim();
                if (newName.isNotEmpty) {
                  await repo.setRoomName(newName);
                  if (!mounted) return;
                  setState(() {});
                }
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: Text(s.tr('save')),
            ),
          ],
        ),
      );
    } finally {
      controller.dispose();
    }
  }

  void _showInfoDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.air_rounded, color: Colors.blueAccent),
            const SizedBox(width: 8),
            Expanded(child: Text(s.tr('info_title'))),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              s.tr('info_headline'),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Text(s.tr('info_b1')),
            Text(s.tr('info_b2')),
            Text(s.tr('info_b3')),
            Text(s.tr('info_b4')),
            Text(s.tr('info_b5')),
            const SizedBox(height: 12),
            Text(
              s.tr('info_devices'),
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              UpgradeProDialog.show(context);
            },
            child: Text(
              s.tr('info_pro_btn'),
              style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.bold),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(s.tr('info_ok')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final currentLang = AppLocaleController.instance.language;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF121418) : const Color(0xFFF3F5F9),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        title: Text(
          s.tr('app_title'),
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        actions: [
          // Hardware status chip
          Padding(
            padding: const EdgeInsets.only(right: 4.0),
            child: Chip(
              avatar: Icon(
                _hasIrHardware ? Icons.check_circle : Icons.warning_amber_rounded,
                color: _hasIrHardware ? Colors.green : Colors.orange,
                size: 14,
              ),
              label: Text(
                _hasIrHardware ? s.tr('ir_ready') : s.tr('ir_missing'),
                style: const TextStyle(fontSize: 10),
              ),
              backgroundColor: _hasIrHardware
                  ? Colors.green.withAlpha(30)
                  : Colors.orange.withAlpha(30),
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
            ),
          ),
          // Language switcher (ZH / BM / EN)
          PopupMenuButton<AppLanguage>(
            tooltip: s.tr('language_tooltip'),
            initialValue: currentLang,
            onSelected: (lang) => AppLocaleController.instance.setLanguage(lang),
            itemBuilder: (context) => AppLanguage.values.map((lang) {
              final selected = lang == currentLang;
              return PopupMenuItem<AppLanguage>(
                value: lang,
                child: Row(
                  children: [
                    SizedBox(
                      width: 24,
                      child: selected
                          ? const Icon(Icons.check_rounded, size: 18, color: Colors.blueAccent)
                          : null,
                    ),
                    Text(
                      lang.nativeName,
                      style: TextStyle(
                        fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      lang.shortLabel,
                      style: const TextStyle(fontSize: 11, color: Colors.grey),
                    ),
                  ],
                ),
              );
            }).toList(),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.language_rounded, size: 19),
                  const SizedBox(width: 2),
                  Text(
                    currentLang.shortLabel,
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.info_outline_rounded),
            onPressed: _showInfoDialog,
            tooltip: s.tr('about_tooltip'),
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
                tooltip: isPro
                    ? s.tr('pro_tooltip_active')
                    : s.tr('pro_tooltip_upgrade'),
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
              // 1. Searchable Brand Selector (opens vertical search list sheet)
              _buildBrandSelector(isDark),
              const SizedBox(height: 12),

              // 2. Active Model Dropdown Card + Auto-Match button
              _buildModelSelector(isDark),
              const SizedBox(height: 16),

              // 3. LCD Digital Display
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
                s.tr('footer', {'count': '${AcBrand.values.length}'}),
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

  /// Tappable search bar + active brand summary card opening the vertical BrandPickerSheet.
  Widget _buildBrandSelector(bool isDark) {
    final brand = repo.currentBrand;
    final state = repo.currentState;
    final isBrandOn = state.isPowerOn;
    final roomName = _displayRoom(brand);

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E222A) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: brand.brandColor.withAlpha(isDark ? 90 : 60),
          width: 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: brand.brandColor.withAlpha(isDark ? 40 : 20),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          // Search trigger bar
          InkWell(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(17)),
            onTap: _openBrandPicker,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF262C38) : const Color(0xFFF3F6FB),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.search_rounded,
                    size: 19,
                    color: isDark ? Colors.white60 : Colors.black54,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      s.tr('search_brand_card_hint', {
                        'count': '${AcBrand.values.length}',
                      }),
                      style: TextStyle(
                        fontSize: 12.5,
                        color: isDark ? Colors.white54 : Colors.black54,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 20,
                    color: isDark ? Colors.white54 : Colors.black45,
                  ),
                ],
              ),
            ),
          ),
          // Active brand summary row
          InkWell(
            borderRadius: const BorderRadius.vertical(bottom: Radius.circular(17)),
            onTap: _openBrandPicker,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: brand.brandColor.withAlpha(isDark ? 50 : 26),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(brand.icon, color: brand.brandColor, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.brandName(brand),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.white : Colors.black87,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Text(
                              roomName,
                              style: TextStyle(
                                fontSize: 11,
                                color: isDark ? Colors.white54 : Colors.black54,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: isBrandOn ? Colors.greenAccent : Colors.grey,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              isBrandOn
                                  ? s.tr('status_on_temp', {'temp': '${state.temp}'})
                                  : s.tr('status_off'),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: isBrandOn
                                    ? (isDark ? Colors.greenAccent : Colors.green[700])
                                    : (isDark ? Colors.white38 : Colors.black45),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: brand.brandColor.withAlpha(isDark ? 45 : 22),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      s.tr('switch_label'),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: brand.brandColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModelSelector(bool isDark) {
    final models = repo.getModelsForBrand(repo.currentBrand);
    final items = models.map((model) {
      final isHighlighted = model.displayName.contains('★');
      return DropdownMenuItem<String>(
        value: model.id,
        child: Text(
          model.displayName,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isHighlighted ? FontWeight.bold : FontWeight.normal,
            color: isHighlighted ? repo.currentBrand.brandColor : null,
          ),
        ),
      );
    }).toList();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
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
          Icon(Icons.settings_remote_rounded, size: 19, color: repo.currentBrand.brandColor),
          const SizedBox(width: 8),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: repo.currentRemoteId,
                isExpanded: true,
                icon: const Icon(Icons.arrow_drop_down_rounded),
                items: items,
                onChanged: (newId) async {
                  if (newId != null) {
                    await repo.selectRemote(newId);
                    if (mounted) setState(() {});
                  }
                },
              ),
            ),
          ),
          const SizedBox(width: 6),
          FilledButton.tonalIcon(
            onPressed: () async {
              final matched = await AutoMatchDialog.show(
                context,
                repository: repo,
              );
              if (matched == true && mounted) {
                setState(() {});
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      s.tr('switched_model', {'model': repo.currentModelDisplayName}),
                    ),
                    duration: const Duration(seconds: 2),
                  ),
                );
              }
            },
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              backgroundColor: repo.currentBrand.brandColor.withAlpha(isDark ? 50 : 28),
              foregroundColor: repo.currentBrand.brandColor,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            icon: const Icon(Icons.auto_fix_high_rounded, size: 15),
            label: Text(
              s.tr('auto_match_btn'),
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLcdDisplay(bool isDark) {
    final isPowerOn = repo.isPowerOn;
    final mode = repo.currentMode;
    final isTempDisabled = mode == AcMode.fan && !repo.supportsTempInFanMode;
    final brand = repo.currentBrand;
    final brandTint = brand.brandColor;

    final gradientColors = isDark
        ? [Color.lerp(const Color(0xFF141820), brandTint, 0.14)!, const Color(0xFF10131A)]
        : [Color.lerp(const Color(0xFFF0F4F8), brandTint, 0.08)!, const Color(0xFFE3E9F0)];

    final borderColor = isDark
        ? Color.lerp(const Color(0xFF2B3342), brandTint, 0.35)!
        : Color.lerp(const Color(0xFFC8D3E0), brandTint, 0.30)!;

    final digitColor = isDark ? const Color(0xFFE8F5E9) : const Color(0xFF1B2E2B);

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
                        '${s.brandShortName(brand)} · ${_displayRoom(brand)}',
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

              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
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
                          isPowerOn ? s.tr('lcd_on') : s.tr('lcd_off'),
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
              key: ValueKey('${brand.id}_${isPowerOn}_${mode.id}_${repo.currentTemp}'),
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
                    s.tr('lcd_off_hint'),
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
              _buildLcdBadge(
                icon: _getModeIcon(mode),
                label: isPowerOn ? s.modeLabel(mode) : s.tr('lcd_mode_off'),
                isDark: isDark,
              ),
              _buildLcdBadge(
                icon: Icons.air_rounded,
                label: isPowerOn ? s.fanLabel(repo.currentFan) : s.tr('lcd_mode_off'),
                isDark: isDark,
              ),
              _buildLcdBadge(
                icon: Icons.swap_vert_rounded,
                label: isPowerOn ? _getSwingLabel() : s.tr('lcd_mode_off'),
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
    final brandShort = s.brandShortName(repo.currentBrand);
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
                ? s.tr('power_on_hint', {'brand': brandShort})
                : s.tr('power_off_hint', {'brand': brandShort}),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: repo.isPowerOn ? Colors.redAccent : Colors.green,
            ),
          ),

          const SizedBox(height: 22),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildCircularButton(
                icon: Icons.remove_rounded,
                label: s.tr('temp_down'),
                color: Colors.blueAccent,
                isDark: isDark,
                onTap: () => _changeTemp(-1),
              ),
              _buildCircularButton(
                icon: Icons.add_rounded,
                label: s.tr('temp_up'),
                color: Colors.deepOrangeAccent,
                isDark: isDark,
                onTap: () => _changeTemp(1),
              ),
            ],
          ),

          const SizedBox(height: 20),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildCircularButton(
                icon: Icons.tune_rounded,
                label: s.tr('btn_mode'),
                color: Colors.purpleAccent,
                isDark: isDark,
                onTap: _cycleMode,
              ),
              _buildCircularButton(
                icon: Icons.air_rounded,
                label: s.tr('btn_fan'),
                color: isDark ? Colors.tealAccent : Colors.teal,
                isDark: isDark,
                onTap: _cycleFan,
              ),
              _buildCircularButton(
                icon: Icons.swap_vert_rounded,
                label: s.tr('btn_swing'),
                color: repo.supportsSwing
                    ? (isDark ? Colors.cyanAccent : Colors.cyan.shade700)
                    : Colors.grey,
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
    final supportsHeat = repo.supportedModes.contains(AcMode.heat);
    final supportsDry = repo.supportedModes.contains(AcMode.dry);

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
            s.tr('presets_title', {'brand': s.brandShortName(repo.currentBrand)}),
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ActionChip(
                avatar: const Icon(Icons.ac_unit, size: 14, color: Colors.blueAccent),
                label: Text(s.tr('preset_26_cool')),
                onPressed: () => _applyPreset(AcMode.cool, 26, 1),
              ),
              ActionChip(
                avatar: const Icon(Icons.ac_unit, size: 14, color: Colors.cyan),
                label: Text(s.tr('preset_24_cool')),
                onPressed: () => _applyPreset(AcMode.cool, 24, 2),
              ),
              if (supportsHeat)
                ActionChip(
                  avatar: const Icon(Icons.wb_sunny, size: 14, color: Colors.orangeAccent),
                  label: Text(s.tr('preset_22_heat')),
                  onPressed: () => _applyPreset(AcMode.heat, 22, 1),
                ),
              if (supportsDry)
                ActionChip(
                  avatar: const Icon(Icons.water_drop, size: 14, color: Colors.teal),
                  label: Text(s.tr('preset_25_dry')),
                  onPressed: () => _applyPreset(AcMode.dry, 25, 3),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
