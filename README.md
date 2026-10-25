# ❄️ AC Remote (万能空调红外遥控器)

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)
[![Flutter](https://img.shields.io/badge/Flutter-3.27+-blue.svg)](https://flutter.dev)
[![Platform](https://img.shields.io/badge/Platform-Android-green.svg)](https://developer.android.com)
[![No Ads](https://img.shields.io/badge/Ads-0%25%20Pure-brightgreen.svg)]()

> **打造属于自己的纯净万能遥控器 —— 零广告、零内购、零网络权限、秒速发射。**

---

## 📖 项目背景

市场上很多空调遥控 App 充斥着**烦人的开屏广告、弹窗诱导订阅、付费墙以及滥用的隐私权限**。

本项目旨在构建一个完全自主可控、极简高效的万能空调遥控开源工具（**AC Remote**）：
- **当前版本**：深度解码并完整内嵌松下（Panasonic）全系 10 款遥控器的原生脉冲码库（默认型号 #10）。
- **通用架构扩展**：后续将持续接入三菱（Mitsubishi）、大金（Daikin）、格力等更多品牌的离线红外协议，打造纯粹好用的本地万能空调遥控器。

---

## ✨ 核心特性

- 🚫 **绝对纯净**：0 广告、0 追踪 SDK、不索取网络权限（`INTERNET` 权限甚至都不需要）。
- 📡 **硬件原生驱动**：直接调用 Android 底层 `ConsumerIrManager`，毫秒级响应，与实体遥控器体验无异。
- 🎯 **多品牌/型号通用架构**：首批深度还原松下全系列遥控（默认型号 #10，支持制冷、制热、送风、除湿 4 种模式，4 档风速与 16°C~30°C 精准控温），后续持续拓展三菱等品牌。
- 📱 **拟真 LCD 界面**：高仿实体遥控器液晶屏，实时显示运转状态、模式徽标、风速档位与温度，按键伴随触觉微震反馈（Haptic Feedback）。
- ⚡ **一键快捷场景**：内置 26°C 舒适制冷、24°C 清爽制冷、22°C 温暖制热、极速除湿等常用场景。
- 🎨 **专属质感图标**：定制科技蓝发光气流与温度液晶指示的高清 App 启动图标与 Favicon。

---

## 🛠️ 硬件与系统要求

- **操作系统**：Android 5.0 (API 21) 及以上。
- **硬件要求**：手机机身需自带**红外发射器（IR Blaster）**。
  - 支持大部分带有红外孔的小米（Xiaomi）、红米（Redmi）、真我（Realme）、华为（Huawei）、荣耀（Honor）、Vivo / iQOO 等机型。
  - 软件启动时会自动检测机身是否具备红外硬件，并在顶栏提示状态。

---

## 🔬 技术原理简析

本项目直接采用松下空调的 Pronto Hex 时序解码方案，其编码结构如下：

```
Pronto Hex 结构:
[0000] [0073] [0000] [009A] [007E] [0040] [0010] [0010] ...
  │      │      │      │      └────── 脉冲与间隙周期数 (Pulse/Space Cycles)
  │      │      └──────┴───────────── Burst Pair 计数
  │      └────────────────────────── 载波频率分频常数 (如 0x0073)
  └───────────────────────────────── Learned Raw 格式标识
```

1. **载波频率转换**：
   $$\text{Carrier Frequency (Hz)} = \frac{1,000,000}{\text{Divisor} \times 0.241246} \approx 38\,000\text{ Hz (38kHz)}$$
2. **微秒时序转换**：
   $$\text{Period}(\mu s) = \frac{1,000,000}{\text{Frequency}}$$
   $$\text{Duration}(\mu s) = \text{Hex Cycles} \times \text{Period}(\mu s)$$
3. **发射驱动**：
   将最终计算出的微秒级高低电平交替数组传入 Android 系统：
   ```kotlin
   consumerIrManager.transmit(frequency, pattern)
   ```

---

## 🚀 自行构建与运行

如果你想自己编译代码：

```bash
# 1. 克隆代码仓库
git clone https://github.com/<your-username>/panasonic_ir_remote.git
cd panasonic_ir_remote

# 2. 安装 Flutter 依赖
flutter pub get

# 3. 运行代码检查与测试
flutter test

# 4. 构建 Release APK
flutter build apk --release

# 编译生成的文件位于:
# build/app/outputs/flutter-apk/app-release.apk
```

---

## 📄 开源许可证

本项目基于 [MIT 许可证](LICENSE) 开源，仅用于学习交流及个人无广告合法替代使用。
