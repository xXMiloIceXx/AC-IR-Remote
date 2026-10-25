# ❄️ AC Remote (万能空调红外遥控器)

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)
[![Flutter](https://img.shields.io/badge/Flutter-3.27+-blue.svg)](https://flutter.dev)
[![Platform](https://img.shields.io/badge/Platform-Android-green.svg)](https://developer.android.com)
[![No Ads](https://img.shields.io/badge/Ads-0%25%20Pure-brightgreen.svg)]()

> **打造属于自己的纯净万能遥控器 —— 零广告、零内购、零网络权限、双品牌全功能秒速发射。**

---

## 📖 项目背景

市场上绝大多数空调遥控 App 充斥着**烦人的开屏广告、流氓弹窗、诱导高额订阅以及滥用的隐私权限**。

本项目旨在构建一个完全自主可控、极简高效的万能空调遥控开源工具（**AC Remote**）：
- 🌿 **纯净离线**：不需要联网权限，无任何第三方广告 SDK。
- ❄️ **多品牌原生支持**：
  - **松下 (Panasonic)**：全系 10 款遥控器（默认型号 #10，采用动态 19 字节全功能协议，支持制冷、制热、除湿调温、自动、送风、4 档风速与扫风风向）。
  - **三菱 (Mitsubishi)**：提取自官方码库的 AC1 至 AC21 共 21 款离线型号，涵盖全系 240 组完整状态帧及独立按键模式。
- 📱 **一键切换品牌**：顶部直观提供 **松下 Panasonic** 与 **三菱 Mitsubishi** 分段切换器，型号选择自动联动。

---

## ✨ 核心特性

- 🚫 **绝对纯净**：0 广告、0 追踪 SDK、不索取网络权限（`INTERNET` 权限甚至都不需要）。
- 📡 **硬件原生直驱**：直接调用 Android 底层 `ConsumerIrManager` 原生红外 API，毫秒级响应，与实体遥控器体验无异。
- 🔄 **双格式发射引擎**：
  - **Pronto Hex 引擎**：支持松下等采用 Pronto 编码规范的协议。
  - **Raw Microseconds 引擎**：支持三菱等直接定义微秒时序高低电平交替序列的高精度载波协议。
- 📱 **拟真 LCD 界面**：高仿实体遥控器液晶屏，实时显示运转状态、模式徽标、风速档位与温度，按键伴随触觉微震反馈（Haptic Feedback）。
- ⚡ **一键快捷场景**：内置 26°C 舒适制冷、24°C 清爽制冷、22°C 温暖制热、极速除湿等常用场景。
- 🎨 **专属质感图标**：定制科技蓝发光气流与温度液晶指示的高清 App 启动图标与 Favicon。

---

## 🎛️ 支持品牌与型号详情

| 品牌 | 型号数量 | 核心功能与亮点 |
| :--- | :--- | :--- |
| **松下 Panasonic** | 10 款 (#1 ~ #10) | **型号 #10 完整支持**：动态 19 字节原生时序计算，除湿/自动模式支持控温，支持 1~3 档及 Auto 风速，支持自动扫风与固定风向。型号 #1~#9 采用离线码库。 |
| **三菱 Mitsubishi** | 21 款 (AC1 ~ AC21) | **AC4 ~ AC21**：完整 240 组状态帧（包含温度 16°C~30°C、风速 1~3/Auto、制冷/制热、扫风开关组合）。<br>**AC2**：52 组精简制冷状态帧。<br>**AC1、AC3**：独立按键时序模式（独立温度键、独立风速键）。 |

---

## 🛠️ 硬件与系统要求

- **操作系统**：Android 5.0 (API 21) 及以上。
- **硬件要求**：手机机身需自带**红外发射器（IR Blaster）**。
  - 支持大部分带有红外孔的小米（Xiaomi）、红米（Redmi）、真我（Realme）、华为（Huawei）、荣耀（Honor）、Vivo / iQOO 等机型。
  - 软件启动时会自动检测机身是否具备红外硬件，并在顶栏提示状态。

---

## 🔬 技术原理简析

### 1. 松下 Pronto Hex 转换
Pronto 格式通过基准时钟将周期数转换为微秒脉冲：
$$\text{Carrier Frequency (Hz)} = \frac{1,000,000}{\text{Divisor} \times 0.241246} \approx 38\,000\text{ Hz (38kHz)}$$
$$\text{Duration}(\mu s) = \text{Hex Cycles} \times \frac{1,000,000}{\text{Frequency}}$$

### 2. 三菱 Raw 时序直发
三菱码库中存储载波频率（如 38167 Hz）以及高低电平交替微秒时间数组（如 `3354, 1664, 416, 1248...`），底层通过 JNI 直接交由 Android 原生驱动发射：
```kotlin
irManager.transmit(frequency, pattern)
```

---

## 🚀 自行构建与运行

```bash
# 1. 克隆代码仓库
git clone https://github.com/<your-username>/panasonic_ir_remote.git
cd panasonic_ir_remote

# 2. 安装 Flutter 依赖
flutter pub get

# 3. 运行单元测试
flutter test

# 4. 构建 Release APK
flutter build apk --release

# 编译生成的文件位于:
# build/app/outputs/flutter-apk/app-release.apk
```

---

## 📄 开源许可证

本项目基于 [MIT 许可证](LICENSE) 开源，仅用于学习交流及个人无广告合法替代使用。
