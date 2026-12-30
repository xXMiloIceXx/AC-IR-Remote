# ❄️ AC Remote (万能空调红外遥控器)

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)
[![Flutter](https://img.shields.io/badge/Dart-%5E3.6.0-blue.svg)](https://flutter.dev)
[![Platform](https://img.shields.io/badge/Android-API%2024%2B-green.svg)](https://developer.android.com)
[![Protocols](https://img.shields.io/badge/Brands%20%7C%20Protocols-11%20%7C%2017-0D6EFD.svg)]()

> **基于 Flutter + Android `ConsumerIrManager` 打造的轻量级多品牌空调红外遥控器 —— 11 大主流品牌、17 套纯 Dart 协议编码器、一键试码匹配、中/马/英三语支持。**

---

## ✨ 核心特性

- 🎛️ **11 大主流品牌 / 17 套纯 Dart 协议编码器**：内置轻量化红外帧与校验和编码器，并保留松下静态 Pronto 备选码库（`assets/all_remotes.json`，约 2.1 MB；非 Web 平台通过 `Isolate.run` 异步解码，不阻塞首帧启动）。
- 🌍 **三语本地化（中文 / Bahasa Melayu / English）**：启动时自动识别系统语言，支持应用内随时切换并持久化保存。
- 🔍 **品牌搜索 & 一键试码匹配向导**：顶部搜索框支持按中英文品牌名、兼容 OEM 贴牌关键词（如 Toshiba、Carrier、National、Kelvinator、Daewoo）或自定义房间名筛选；通过 `AutoMatchDialog` 逐方案发射测试码快速锁定可用协议。
- 💾 **独立多空调状态持久化**：通过 `SharedPreferences` 为每个品牌独立记忆**上次选中的协议型号**、电源状态、模式、温度、风速、扫风与自定义房间名，切换品牌或重启 App 互不干扰。
- 📡 **Android 硬件原生直驱**：通过 `MethodChannel('com.xxjsxx.acremote/ir')` 调用系统 `ConsumerIrManager`，支持 **Pronto Hex** 与 **Raw 微秒时序**双引擎发射，并在 Dart 端与 Kotlin 原生端双重校验载波频率、正值及偶长度脉冲数组（兼容 Realme UI / ColorOS）。
- 📱 **拟真 LCD 界面 & 触觉反馈**：实时展示开关机、温度、模式、风速、扫风与红外发射脉冲指示，支持深色/浅色主题与常用快捷预设（舒适制冷、清爽制冷、制热、除湿）。
- 💳 **内购与广告架构**：
  - 已集成 Google Play Billing（`in_app_purchase: ^3.2.3`，通过本地覆盖 `packages/in_app_purchase_android` 适配 Play Billing `8.0.0`），支持终身买断商品 `ac_remote_lifetime_pro` 与恢复购买（基于 `purchaseStream` 异步同步）。
  - 已接入 `google_mobile_ads: ^6.0.0`，当前 Phase 1 由 `MonetizationService.kAdsEnabled = false` 总开关关闭；如需启用广告，请在发布前替换正式 AdMob App ID 与广告单元 ID。

---

## 🎛️ 支持品牌与协议一览

| 品牌 | 兼容 / 常见贴牌别名 | 已注册纯 Dart 编码器 |
| :--- | :--- | :--- |
| **松下 Panasonic** | National / CS-Series | `remote_10` (19B Pronto ★)、`panasonic_27b` (27B 双帧)、`panasonic_32b` (32-bit 老款) + `assets/all_remotes.json` 静态备选库 |
| **大金 Daikin** | ARC433 / Inverter | `daikin_arc433` (35B 通用)、`daikin_152` (19B 新款变频)、`daikin_216` (27B 旗舰款) |
| **三菱 Mitsubishi** | Electric / Heavy | `mitsubishi_112` (14B 通用 ★)、`mitsubishi_136` (17B 新款) |
| **美的 Midea** | Toshiba / Carrier / Comfee / York / Coolix | `coolix_24` (3B+反码通用 ★)、`midea_48` (6B 变频) |
| **格力 Gree** | Kelvinator / Cooper&Hunter / YAC | `gree_yac` (8B 通用 ★) |
| **LG** | GoldStar | `lg_28b` (28-bit 通用 ★) |
| **海尔 Haier** | YR-W02 | `haier_yrw02` (14B MSB 通用 ★) |
| **三星 Samsung** | Smart 14B / 21B | `samsung_ac` (14/21B 智能款 ★) |
| **夏普 Sharp** | Plasmacluster | `sharp_ac` (13B 通用 ★) |
| **日立 Hitachi** | 13-byte Universal | `hitachi_ac` (13B 通用 ★) |
| **TCL** | Daewoo | `tcl_ac` (14B 通用 ★) |

> 每个编码器在 `AcIrEncoder` 上声明自身能力（如温度上下限、风速档位、是否支持扫风、送风模式是否支持调温及可用摆风方向列表），UI 根据当前选中协议动态适配。

---

## 📁 项目结构

```text
AC-IR-Remote/
├── android/app/src/main/kotlin/com/xxjsxx/acremote/
│   └── MainActivity.kt              # ConsumerIrManager 原生桥接与边界校验
├── assets/
│   ├── all_remotes.json             # 松下静态 Pronto Hex 备选码库 (~2.1 MB)
│   └── app_icon.png
├── lib/
│   ├── main.dart                    # 应用入口、主题、Locale 与服务初始化
│   ├── l10n/
│   │   └── app_localizations.dart   # zh / ms / en 三语控制器与文案表
│   ├── models/
│   │   └── remote_model.dart        # AcBrand、AcMode、AcSwing、IrSignal、AcDeviceState、RemoteData
│   ├── services/
│   │   ├── ir_service.dart          # MethodChannel 封装与 IrSignal 统一分发
│   │   ├── monetization_service.dart# Google Play Billing 与 AdMob 服务
│   │   ├── remote_repository.dart   # 品牌/型号/独立状态持久化与信号路由
│   │   └── protocols/
│   │       ├── ac_ir_encoder.dart   # 协议编码器抽象基类与通用位调制/校验和工具
│   │       ├── protocol_registry.dart # 全部 17 套编码器注册表
│   │       ├── panasonic_protocol.dart
│   │       ├── daikin_protocol.dart
│   │       ├── mitsubishi_protocol.dart
│   │       ├── midea_coolix_protocol.dart
│   │       ├── gree_protocol.dart
│   │       ├── lg_protocol.dart
│   │       ├── haier_protocol.dart
│   │       ├── samsung_protocol.dart
│   │       └── sharp_hitachi_tcl.dart
│   └── ui/
│       ├── remote_screen.dart       # 主遥控界面（LCD + 按键区 + 预设）
│       ├── brand_picker_sheet.dart  # 可搜索的品牌选择弹窗
│       ├── auto_match_dialog.dart   # 一键自动试码向导
│       └── upgrade_pro_dialog.dart  # Pro 终身版购买与恢复弹窗
├── packages/
│   └── in_app_purchase_android/     # 本地 override（Play Billing 8.0.0 / compileSdk 36 / Java 17）
└── test/
    └── widget_test.dart             # 模型、协议校验和/边界、仓库与 Widget 测试
```

---

## 🛠️ 系统要求与权限

- **操作系统**：Android 7.0 (API 24) 及以上（`compileSdk` / `targetSdk` 36，Java / Kotlin 17）。
- **硬件要求**：手机需自带**红外发射器（IR Blaster）**，如部分小米、红米、Realme、OPPO、Vivo 等机型。
- **Android 权限声明**：
  - `TRANSMIT_IR`：调用系统红外发射硬件。
  - `INTERNET`、`ACCESS_NETWORK_STATE`：Google Play 结算与广告 SDK 所需。
  - `com.android.vending.BILLING`：Google Play 应用内购买。
  - `com.google.android.gms.permission.AD_ID`：Google Mobile Ads SDK 声明（当前广告默认由 `kAdsEnabled = false` 关闭）。

---

## 🔬 技术原理简析

### 1. Pronto Hex 调制
Pronto 格式通过基准时钟将周期数转换为微秒脉冲：

$$\text{Carrier Frequency (Hz)} = \frac{1{,}000{,}000}{\text{Divisor} \times 0.241246} \approx 38\,000\text{ Hz}$$

$$\text{Duration}(\mu\text{s}) = \text{Hex Cycles} \times \frac{1{,}000{,}000}{\text{Frequency}}$$

### 2. Raw 微秒时序直发
纯 Dart 协议编码器直接生成高低电平交替的微秒脉冲数组（经 `AcIrEncoder.ensureEvenPattern(...)` 保证偶长度），由 Kotlin 原生端校验后交由 `ConsumerIrManager` 发射：

```kotlin
irManager.transmit(freq, pattern)
```

---

## 🚀 构建与测试

```bash
# 1. 克隆仓库
git clone https://github.com/xXMiloIceXx/AC-IR-Remote.git
cd AC-IR-Remote

# 2. 安装 Flutter 依赖
flutter pub get

# 3. 静态分析
dart analyze lib test

# 4. 运行单元测试与 Widget 测试
flutter test

# 5. 构建 Release APK（需在本地配置 android/key.properties）
flutter build apk --release
```

> **发布前检查**：若将 `MonetizationService.kAdsEnabled` 改为 `true`，请同步替换 `android/app/src/main/AndroidManifest.xml` 中的 `APPLICATION_ID` 以及 `lib/services/monetization_service.dart` 中的 `bannerAdUnitId` / `interstitialAdUnitId` 测试 ID。

---

## 📄 开源许可证

本项目基于 [MIT 许可证](LICENSE) 开源。
