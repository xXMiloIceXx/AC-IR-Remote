import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/remote_model.dart';

/// Supported languages for Malaysia's three major locales.
enum AppLanguage {
  zh('zh', '中', '中文', Locale('zh')),
  ms('ms', 'BM', 'Bahasa Melayu', Locale('ms')),
  en('en', 'EN', 'English', Locale('en'));

  final String code;
  final String shortLabel;
  final String nativeName;
  final Locale locale;

  const AppLanguage(this.code, this.shortLabel, this.nativeName, this.locale);

  static AppLanguage fromCode(String? code) {
    return AppLanguage.values.firstWhere(
      (lang) => lang.code == code,
      orElse: () => AppLanguage.en,
    );
  }
}

/// Global locale controller persisted via SharedPreferences.
class AppLocaleController extends ChangeNotifier {
  AppLocaleController._();
  static final AppLocaleController instance = AppLocaleController._();

  static const String _prefKey = 'app_locale_code';

  AppLanguage _language = AppLanguage.zh;

  AppLanguage get language => _language;
  Locale get locale => _language.locale;
  AppStrings get strings => AppStrings(_language);

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final savedCode = prefs.getString(_prefKey);
    if (savedCode != null && AppLanguage.values.any((l) => l.code == savedCode)) {
      _language = AppLanguage.fromCode(savedCode);
    } else {
      final sysCode = PlatformDispatcher.instance.locale.languageCode.toLowerCase();
      if (sysCode.startsWith('zh')) {
        _language = AppLanguage.zh;
      } else if (sysCode.startsWith('ms') || sysCode.startsWith('id')) {
        _language = AppLanguage.ms;
      } else {
        _language = AppLanguage.en;
      }
    }
    notifyListeners();
  }

  Future<void> setLanguage(AppLanguage lang) async {
    if (_language == lang) return;
    _language = lang;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefKey, lang.code);
    notifyListeners();
  }
}

/// Locale seeder containing all app copy for zh, ms, and en.
class AppStrings {
  final AppLanguage language;

  const AppStrings(this.language);

  static const Map<AppLanguage, Map<String, String>> _seed = {
    AppLanguage.zh: {
      'app_title': 'AC Remote',
      'ir_ready': '红外就绪',
      'ir_missing': '未检测到红外',
      'language_tooltip': '切换语言',
      'about_tooltip': '关于与说明',
      'pro_tooltip_active': 'Pro 终身尊享版 (去广告)',
      'pro_tooltip_upgrade': '升级 Pro 终身版 / 去除广告',
      'search_brand_hint': '搜索空调品牌（如 大金 / Daikin / Toshiba）',
      'search_brand_card_hint': '搜索或切换空调品牌（{count} 大品牌）',
      'switch_label': '切换',
      'picker_title': '选择空调品牌',
      'picker_empty': '未找到匹配的品牌，请换个关键词试试',
      'picker_protocols': '{count} 套协议',
      'picker_current': '当前',
      'status_on_temp': '开机 · {temp}°C',
      'status_off': '关机待机',
      'auto_match_btn': '试码匹配',
      'match_title': '{brand} · 一键自动试码向导',
      'match_plan': '方案 {current}/{total}',
      'match_instruction': '将手机红外口对准空调，点击下方发射测试码；若空调响“滴”声或启动，即点击确认。',
      'match_test_btn': '发射测试码 (24°C 制冷开机)',
      'match_sent': '已发射方案 {current}/{total} 测试码，请留意空调是否响“滴”声。',
      'match_no_signal': '此方案暂无可用的开机测试码，请尝试下一方案。',
      'match_failed': '发射失败：{error}',
      'match_prev': '上一个',
      'match_next': '下一个方案',
      'match_confirm': '匹配成功，使用此方案',
      'match_empty': '当前品牌暂无可试码协议',
      'switched_model': '已切换至：{model}',
      'switched_brand': '已切换至：{brand}（{room}）\n状态：{status}',
      'status_on_detail': '已开机 · {temp}°C · {mode}',
      'status_off_detail': '待机关机中',
      'ir_code_missing': '未找到当前状态对应的红外编码',
      'ir_pronto_empty': 'Pronto Hex 编码为空',
      'ir_send_failed': '红外发射失败: {error}',
      'fan_no_temp': '送风模式仅吹风，无压缩机温控',
      'swing_unsupported': '当前型号不支持扫风控制',
      'lcd_on': '运行中 ON',
      'lcd_off': '待关机 OFF',
      'lcd_off_hint': '当前空调已关机 · 点击下方电源键开启',
      'lcd_mode_off': '关机',
      'swing_fixed': '固定',
      'swing_on': '扫风 开',
      'swing_off': '固定 关',
      'fan_auto': '自动 Auto',
      'fan_speed': '{n}档',
      'power_on_hint': '【{brand}】运行中 · 点击关机',
      'power_off_hint': '【{brand}】待机中 · 点击开机',
      'temp_down': '降温 -',
      'temp_up': '升温 +',
      'btn_mode': '模式切换',
      'btn_fan': '风速调节',
      'btn_swing': '扇叶风向',
      'presets_title': '【{brand}】常用一键直达',
      'preset_26_cool': '26°C 舒适制冷',
      'preset_24_cool': '24°C 清爽制冷',
      'preset_22_heat': '22°C 暖房制热',
      'preset_25_dry': '25°C 舒爽除湿',
      'footer': '空调红外遥控器 · 纯代码多品牌协议 ({count} 大品牌)',
      'room_dialog_title': '设置【{brand}】位置',
      'room_dialog_desc': '为本台空调自定义房间名称，方便直观辨认：',
      'room_field_label': '房间/空调别名',
      'room_quick_label': '常用标签：',
      'cancel': '取消',
      'save': '保存',
      'info_title': '关于空调遥控器',
      'info_headline': '❄️ 专业空调红外控制 · 硬件直驱',
      'info_b1': '• 独立空调状态管理：所有品牌遥控器状态完全独立记忆，互不干扰。',
      'info_b2': '• 快速品牌搜索：顶部搜索栏支持按中英文品牌及兼容贴牌关键词快速筛选。',
      'info_b3': '• 支持多品牌：覆盖松下、大金、三菱、美的/东芝/开利、格力、LG、海尔、三星、夏普、日立、TCL 等主流品牌。',
      'info_b4': '• 纯代码协议 + 一键试码：内置轻量级协议编码器与自动试码向导，快速匹配家中空调。',
      'info_b5': '• 硬件直驱：直接调用 Android 底层 ConsumerIrManager 原生发射红外脉冲。',
      'info_devices': '支持机型：小米、红米、Realme、OPPO、Vivo 等自带红外发射孔的 Android 手机。',
      'info_pro_btn': 'Pro / 去广告',
      'info_ok': '我知道了',
      'pro_title_active': '您已尊享 Pro 终身版',
      'pro_title_upgrade': '升级至 Pro 终身买断版',
      'pro_sub_active': '已永久绑定您的 Google Play 账号 · 免除所有广告',
      'pro_sub_upgrade': '一次付费 · 终身使用 · 彻底告别广告干扰',
      'pro_perk1_title': '永久移除所有广告',
      'pro_perk1_sub': '彻底清除底部横幅与插页广告，界面纯净如一',
      'pro_perk2_title': '零干扰毫秒级红外发射',
      'pro_perk2_sub': '开关机、调温、风速、扫风，顺滑无缝响应',
      'pro_perk3_title': '终身绑定 Google Play 账号',
      'pro_perk3_sub': '换新机、重装应用只需点击恢复，永久自动生效',
      'pro_buy_default_price': '永久终身配套',
      'pro_buy_btn': '购买终身配套 ({price})',
      'pro_restore_btn': '已购买过？点此恢复 Google 账号权益',
      'pro_restore_ok': '🎉 成功恢复 Google Play 终身 Pro 配套！',
      'pro_restore_empty': '当前 Google 账号名下暂无已购记录。如果您是第一次购买，请点击上方的「购买终身配套」按钮。',
      'pro_active_banner': '所有 Pro 功能及去广告已终身激活',
      'pro_dev_reset': '🛠️ 开发者测试：恢复为免费带广告版',
      'pro_dev_enable': '🛠️ 开发者测试：一键激活 Pro 终身无广告',
      'pro_dev_enabled_msg': '🎉 开发者测试：已激活 Pro 终身版（已去除全部广告）！',
      'pro_dev_reset_msg': '🔄 开发者测试：已重置为免费版（广告已恢复）。',
    },
    AppLanguage.ms: {
      'app_title': 'AC Remote',
      'ir_ready': 'IR Sedia',
      'ir_missing': 'Tiada IR',
      'language_tooltip': 'Tukar Bahasa',
      'about_tooltip': 'Tentang Aplikasi',
      'pro_tooltip_active': 'Pro Sepanjang Hayat (Tanpa Iklan)',
      'pro_tooltip_upgrade': 'Naik Taraf Pro / Buang Iklan',
      'search_brand_hint': 'Cari jenama (cth: Daikin / Panasonic / Toshiba)',
      'search_brand_card_hint': 'Cari atau tukar jenama aircond ({count} jenama)',
      'switch_label': 'Tukar',
      'picker_title': 'Pilih Jenama Aircond',
      'picker_empty': 'Tiada jenama sepadan ditemui. Cuba kata kunci lain.',
      'picker_protocols': '{count} protokol',
      'picker_current': 'Aktif',
      'status_on_temp': 'HIDUP · {temp}°C',
      'status_off': 'PADAM',
      'auto_match_btn': 'Padan Kod',
      'match_title': '{brand} · Panduan Padanan Kod',
      'match_plan': 'Pelan {current}/{total}',
      'match_instruction': 'Halakan pemancar IR telefon ke aircond dan tekan ujian. Jika aircond berbunyi "bip", tekan sahkan.',
      'match_test_btn': 'Hantar Kod Ujian (24°C Sejuk)',
      'match_sent': 'Kod ujian {current}/{total} dihantar. Sila semak bunyi "bip" aircond.',
      'match_no_signal': 'Pelan ini tiada kod ujian kuasa. Sila cuba pelan seterusnya.',
      'match_failed': 'Gagal hantar: {error}',
      'match_prev': 'Sebelum',
      'match_next': 'Seterusnya',
      'match_confirm': 'Berjaya! Guna Pelan Ini',
      'match_empty': 'Tiada protokol tersedia untuk jenama ini',
      'switched_model': 'Ditukar kepada: {model}',
      'switched_brand': 'Ditukar ke: {brand} ({room})\nStatus: {status}',
      'status_on_detail': 'Hidup · {temp}°C · {mode}',
      'status_off_detail': 'Siap sedia (Padam)',
      'ir_code_missing': 'Kod IR untuk keadaan semasa tidak ditemui',
      'ir_pronto_empty': 'Kod Pronto Hex kosong',
      'ir_send_failed': 'Gagal memancar IR: {error}',
      'fan_no_temp': 'Mod kipas tiada kawalan suhu',
      'swing_unsupported': 'Model ini tidak menyokong mod ayunan',
      'lcd_on': 'HIDUP ON',
      'lcd_off': 'PADAM OFF',
      'lcd_off_hint': 'Aircond dipadam · Tekan butang kuasa untuk hidupkan',
      'lcd_mode_off': 'Padam',
      'swing_fixed': 'Tetap',
      'swing_on': 'Ayun Hidup',
      'swing_off': 'Tetap',
      'fan_auto': 'Auto',
      'fan_speed': 'Tahap {n}',
      'power_on_hint': '[{brand}] Hidup · Tekan untuk padam',
      'power_off_hint': '[{brand}] Padam · Tekan untuk hidup',
      'temp_down': 'Sejuk -',
      'temp_up': 'Panas +',
      'btn_mode': 'Mod',
      'btn_fan': 'Kipas',
      'btn_swing': 'Ayunan',
      'presets_title': '[{brand}] Pintasan Pantas',
      'preset_26_cool': '26°C Sejuk Selesa',
      'preset_24_cool': '24°C Sejuk Segar',
      'preset_22_heat': '22°C Panas',
      'preset_25_dry': '25°C Kering',
      'footer': 'Alat Kawalan Jauh IR Aircond · {count} Jenama Utama',
      'room_dialog_title': 'Tetapkan Lokasi [{brand}]',
      'room_dialog_desc': 'Namakan bilik untuk aircond ini supaya mudah dikenal pasti:',
      'room_field_label': 'Nama Bilik / Alias',
      'room_quick_label': 'Label pantas:',
      'cancel': 'Batal',
      'save': 'Simpan',
      'info_title': 'Tentang Alat Kawalan IR',
      'info_headline': '❄️ Kawalan IR Aircond Profesional',
      'info_b1': '• Memori berasingan: Setiap jenama menyimpan status suhu, mod dan kuasa tersendiri.',
      'info_b2': '• Carian jenama pantas: Cari mengikut jenama utama atau jenama serasi (OEM).',
      'info_b3': '• Sokongan 11 jenama: Panasonic, Daikin, Mitsubishi, Midea/Toshiba/Carrier, Gree, LG, Haier, Samsung, Sharp, Hitachi, TCL.',
      'info_b4': '• Protokol tulen + Padanan automatik untuk mencari kod terbaik dengan mudah.',
      'info_b5': '• Menggunakan pemancar ConsumerIrManager terbina dalam Android.',
      'info_devices': 'Serasi dengan Xiaomi, Redmi, Realme, OPPO, Vivo dan telefon Android yang mempunyai IR blaster.',
      'info_pro_btn': 'Pro / Buang Iklan',
      'info_ok': 'Faham',
      'pro_title_active': 'Anda Ahli Pro Sepanjang Hayat',
      'pro_title_upgrade': 'Naik Taraf ke Pro Sepanjang Hayat',
      'pro_sub_active': 'Dipautkan ke akaun Google Play anda · Tanpa iklan',
      'pro_sub_upgrade': 'Bayar sekali · Guna selamanya · Bebas iklan',
      'pro_perk1_title': 'Buang Semua Iklan Selamanya',
      'pro_perk1_sub': 'Tiada iklan sepanduk atau selingan untuk pengalaman bersih',
      'pro_perk2_title': 'Kawalan IR Pantas Tanpa Gangguan',
      'pro_perk2_sub': 'Kuasa, suhu, kipas dan ayunan bertindak serta-merta',
      'pro_perk3_title': 'Dipautkan ke Akaun Google Play',
      'pro_perk3_sub': 'Tukar telefon atau pasang semula, pulihkan dengan satu ketikan',
      'pro_buy_default_price': 'Pakej Sepanjang Hayat',
      'pro_buy_btn': 'Beli Pakej Pro ({price})',
      'pro_restore_btn': 'Sudah beli? Pulihkan melalui Google Play',
      'pro_restore_ok': '🎉 Pembelian Pro sepanjang hayat berjaya dipulihkan!',
      'pro_restore_empty': 'Tiada rekod pembelian ditemui pada akaun Google ini.',
      'pro_active_banner': 'Semua ciri Pro & bebas iklan telah diaktifkan',
      'pro_dev_reset': '🛠️ Ujian Pembangun: Kembali ke Percuma',
      'pro_dev_enable': '🛠️ Ujian Pembangun: Aktifkan Pro',
      'pro_dev_enabled_msg': '🎉 Ujian pembangun: Mod Pro diaktifkan!',
      'pro_dev_reset_msg': '🔄 Ujian pembangun: Kembali ke mod percuma.',
    },
    AppLanguage.en: {
      'app_title': 'AC Remote',
      'ir_ready': 'IR Ready',
      'ir_missing': 'No IR',
      'language_tooltip': 'Change Language',
      'about_tooltip': 'About',
      'pro_tooltip_active': 'Lifetime Pro (Ad-free)',
      'pro_tooltip_upgrade': 'Upgrade to Lifetime Pro',
      'search_brand_hint': 'Search brand (e.g. Daikin / Panasonic / Toshiba)',
      'search_brand_card_hint': 'Search or switch AC brand ({count} brands)',
      'switch_label': 'Switch',
      'picker_title': 'Select AC Brand',
      'picker_empty': 'No matching brand found. Try another keyword.',
      'picker_protocols': '{count} protocols',
      'picker_current': 'Active',
      'status_on_temp': 'ON · {temp}°C',
      'status_off': 'OFF',
      'auto_match_btn': 'Auto Match',
      'match_title': '{brand} · Auto-Match Wizard',
      'match_plan': 'Option {current}/{total}',
      'match_instruction': 'Point your phone IR blaster at the AC and tap Test. Tap Confirm when the AC beeps or turns on.',
      'match_test_btn': 'Send Test Code (24°C Cool ON)',
      'match_sent': 'Test code {current}/{total} sent. Listen for a beep from your AC.',
      'match_no_signal': 'No power-on test code available for this option. Try the next one.',
      'match_failed': 'Transmit failed: {error}',
      'match_prev': 'Previous',
      'match_next': 'Next Option',
      'match_confirm': 'It Works! Use This',
      'match_empty': 'No protocols available for this brand',
      'switched_model': 'Switched to: {model}',
      'switched_brand': 'Switched to: {brand} ({room})\nStatus: {status}',
      'status_on_detail': 'ON · {temp}°C · {mode}',
      'status_off_detail': 'Standby (OFF)',
      'ir_code_missing': 'No IR code found for the current state',
      'ir_pronto_empty': 'Pronto Hex code is empty',
      'ir_send_failed': 'IR transmit failed: {error}',
      'fan_no_temp': 'Fan mode has no temperature control',
      'swing_unsupported': 'Swing is not supported by this model',
      'lcd_on': 'ON',
      'lcd_off': 'OFF',
      'lcd_off_hint': 'AC is off · Tap the power button to turn on',
      'lcd_mode_off': 'Off',
      'swing_fixed': 'Fixed',
      'swing_on': 'Swing On',
      'swing_off': 'Fixed',
      'fan_auto': 'Auto',
      'fan_speed': 'Speed {n}',
      'power_on_hint': '[{brand}] Running · Tap to turn off',
      'power_off_hint': '[{brand}] Standby · Tap to turn on',
      'temp_down': 'Temp -',
      'temp_up': 'Temp +',
      'btn_mode': 'Mode',
      'btn_fan': 'Fan',
      'btn_swing': 'Swing',
      'presets_title': '[{brand}] Quick Presets',
      'preset_26_cool': '26°C Comfort Cool',
      'preset_24_cool': '24°C Fresh Cool',
      'preset_22_heat': '22°C Warm Heat',
      'preset_25_dry': '25°C Dry Mode',
      'footer': 'AC IR Remote · Pure-Dart Protocols ({count} Brands)',
      'room_dialog_title': 'Set [{brand}] Location',
      'room_dialog_desc': 'Give this AC a room name for easy identification:',
      'room_field_label': 'Room / AC Alias',
      'room_quick_label': 'Quick tags:',
      'cancel': 'Cancel',
      'save': 'Save',
      'info_title': 'About AC Remote',
      'info_headline': '❄️ Native IR Blaster Control',
      'info_b1': '• Independent state: Each brand remembers its own power, mode, and temperature.',
      'info_b2': '• Fast brand search: Filter by brand name or compatible OEM aliases.',
      'info_b3': '• 11 major brands: Panasonic, Daikin, Mitsubishi, Midea/Toshiba/Carrier, Gree, LG, Haier, Samsung, Sharp, Hitachi, TCL.',
      'info_b4': '• Pure-Dart encoders with an Auto-Match wizard to pair quickly.',
      'info_b5': '• Powered directly by Android ConsumerIrManager hardware.',
      'info_devices': 'Compatible with Xiaomi, Redmi, Realme, OPPO, Vivo and Android phones with an IR blaster.',
      'info_pro_btn': 'Pro / No Ads',
      'info_ok': 'Got it',
      'pro_title_active': 'Lifetime Pro Active',
      'pro_title_upgrade': 'Upgrade to Lifetime Pro',
      'pro_sub_active': 'Bound to your Google Play account · Ad-free forever',
      'pro_sub_upgrade': 'One-time purchase · Lifetime access · No ads',
      'pro_perk1_title': 'Remove All Ads Forever',
      'pro_perk1_sub': 'No banner or interstitial ads for a clean remote UI',
      'pro_perk2_title': 'Instant Zero-Interruption IR',
      'pro_perk2_sub': 'Fast response for power, temp, fan, and swing controls',
      'pro_perk3_title': 'Synced with Google Play',
      'pro_perk3_sub': 'Switch phones or reinstall and restore anytime',
      'pro_buy_default_price': 'Lifetime Access',
      'pro_buy_btn': 'Buy Lifetime Pro ({price})',
      'pro_restore_btn': 'Already purchased? Restore via Google Play',
      'pro_restore_ok': '🎉 Lifetime Pro purchase restored!',
      'pro_restore_empty': 'No purchase found on this Google account yet.',
      'pro_active_banner': 'All Pro features & ad-free mode are active',
      'pro_dev_reset': '🛠️ Dev Test: Reset to Free',
      'pro_dev_enable': '🛠️ Dev Test: Activate Pro',
      'pro_dev_enabled_msg': '🎉 Dev test: Pro mode enabled!',
      'pro_dev_reset_msg': '🔄 Dev test: Reset to free mode.',
    },
  };

  String tr(String key, [Map<String, String>? params]) {
    var text = _seed[language]?[key] ?? _seed[AppLanguage.en]?[key] ?? key;
    if (params != null) {
      params.forEach((k, v) {
        text = text.replaceAll('{$k}', v);
      });
    }
    return text;
  }

  List<String> get quickRooms => switch (language) {
        AppLanguage.zh => const ['客厅', '主卧', '次卧', '书房', '儿童房', '办公室'],
        AppLanguage.ms => const ['Ruang Tamu', 'Bilik Utama', 'Bilik Kedua', 'Bilik Kerja', 'Bilik Anak', 'Pejabat'],
        AppLanguage.en => const ['Living Room', 'Master Room', 'Bedroom', 'Study', 'Kids Room', 'Office'],
      };

  String modeLabel(AcMode mode) => switch (language) {
        AppLanguage.zh => mode.labelZh,
        AppLanguage.ms => switch (mode) {
            AcMode.cool => 'Sejuk',
            AcMode.heat => 'Panas',
            AcMode.dry => 'Kering',
            AcMode.auto => 'Auto',
            AcMode.fan => 'Kipas',
          },
        AppLanguage.en => mode.labelEn,
      };

  String swingLabel(AcSwing swing) => switch (language) {
        AppLanguage.zh => swing.label,
        AppLanguage.ms => switch (swing) {
            AcSwing.auto => 'Auto Ayun',
            AcSwing.up => 'Atas',
            AcSwing.mid => 'Tengah',
            AcSwing.down => 'Bawah',
          },
        AppLanguage.en => switch (swing) {
            AcSwing.auto => 'Auto Swing',
            AcSwing.up => 'Up',
            AcSwing.mid => 'Middle',
            AcSwing.down => 'Down',
          },
      };

  String fanLabel(int fanIndex) {
    if (fanIndex == 3) return tr('fan_auto');
    return tr('fan_speed', {'n': '${fanIndex + 1}'});
  }

  String brandName(AcBrand brand) => switch (language) {
        AppLanguage.zh => brand.label,
        AppLanguage.ms || AppLanguage.en => switch (brand) {
            AcBrand.panasonic => 'Panasonic',
            AcBrand.daikin => 'Daikin',
            AcBrand.mitsubishi => 'Mitsubishi',
            AcBrand.midea => 'Midea',
            AcBrand.gree => 'Gree',
            AcBrand.lg => 'LG',
            AcBrand.haier => 'Haier',
            AcBrand.samsung => 'Samsung',
            AcBrand.sharp => 'Sharp',
            AcBrand.hitachi => 'Hitachi',
            AcBrand.tcl => 'TCL',
          },
      };

  String brandShortName(AcBrand brand) => switch (language) {
        AppLanguage.zh => brand.label.split(' ')[0],
        AppLanguage.ms || AppLanguage.en => brandName(brand),
      };

  String brandSubtitle(AcBrand brand) => switch (brand) {
        AcBrand.panasonic => 'National / CS-Series',
        AcBrand.daikin => 'ARC433 / Inverter',
        AcBrand.mitsubishi => 'Electric / Heavy',
        AcBrand.midea => 'Toshiba / Carrier / Comfee / York',
        AcBrand.gree => 'Kelvinator / Cooper&Hunter',
        AcBrand.lg => '28-bit Universal',
        AcBrand.haier => 'YR-W02 / 112-bit',
        AcBrand.samsung => 'Smart 14B / 21B',
        AcBrand.sharp => 'Plasmacluster / 13B',
        AcBrand.hitachi => '13-byte Universal',
        AcBrand.tcl => 'Daewoo / 14B',
      };

  String defaultRoom(AcBrand brand) => switch (language) {
        AppLanguage.zh => brand.defaultRoomName.contains('·')
            ? brand.defaultRoomName.split('·').first.trim()
            : brand.defaultRoomName,
        AppLanguage.ms => switch (brand) {
            AcBrand.panasonic || AcBrand.daikin || AcBrand.gree => 'Ruang Tamu',
            AcBrand.mitsubishi || AcBrand.samsung => 'Bilik Utama',
            AcBrand.midea || AcBrand.tcl => 'Bilik Tidur',
            AcBrand.lg || AcBrand.sharp => 'Bilik Kedua',
            AcBrand.haier || AcBrand.hitachi => 'Bilik Kerja',
          },
        AppLanguage.en => switch (brand) {
            AcBrand.panasonic || AcBrand.daikin || AcBrand.gree => 'Living Room',
            AcBrand.mitsubishi || AcBrand.samsung => 'Master Room',
            AcBrand.midea || AcBrand.tcl => 'Bedroom',
            AcBrand.lg || AcBrand.sharp => 'Guest Room',
            AcBrand.haier || AcBrand.hitachi => 'Study',
          },
      };

  static const Map<AcBrand, List<String>> _searchAliases = {
    AcBrand.panasonic: ['panasonic', '松下', 'national', 'cs'],
    AcBrand.daikin: ['daikin', '大金', 'arc433', 'inverter'],
    AcBrand.mitsubishi: ['mitsubishi', '三菱', 'heavy', 'electric'],
    AcBrand.midea: ['midea', '美的', 'toshiba', '东芝', 'carrier', '开利', 'york', 'comfee', 'coolix'],
    AcBrand.gree: ['gree', '格力', 'kelvinator', 'cooper', 'hunter', 'yac'],
    AcBrand.lg: ['lg', 'goldstar', '空调'],
    AcBrand.haier: ['haier', '海尔', 'yr-w02'],
    AcBrand.samsung: ['samsung', '三星'],
    AcBrand.sharp: ['sharp', '夏普', 'plasmacluster'],
    AcBrand.hitachi: ['hitachi', '日立'],
    AcBrand.tcl: ['tcl', 'daewoo', '大宇'],
  };

  /// Matches a brand against a search query across id, localized names, OEM aliases, and room alias.
  static bool matchesBrandQuery(
    AcBrand brand,
    String query, {
    String customRoom = '',
  }) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    if (brand.id.toLowerCase().contains(q)) return true;
    if (brand.label.toLowerCase().contains(q)) return true;
    if (customRoom.toLowerCase().contains(q)) return true;
    final aliases = _searchAliases[brand] ?? const [];
    return aliases.any((alias) => alias.contains(q));
  }
}
