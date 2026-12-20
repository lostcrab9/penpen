<p align="center">
  <img src="PenPenApp/Resources/Assets.xcassets/AppIconPreview.imageset/AppIconPreview.png" width="96" height="96" alt="PenPen Icon" />
</p>

<h1 align="center">喷喷（PenPen）</h1>

<p align="center">
  <b>极简 iOS AI 语音副键盘 · Minimalist iOS AI Voice Companion Keyboard</b><br/>
  保留苹果原生键盘与手写习惯，说话时切出来原地直喷，自动润色上屏。<br/>
  <sub>Inspired by <a href="https://github.com/robbin/echo">robbin/echo</a> (MIT)</sub>
</p>

---

## 为什么做喷喷？

市面上有很多优秀的 AI 语音输入法，但大多需要替换你的主力键盘，导致苹果原生键盘和手写键位习惯被打乱。

**喷喷**采用「**原生键盘 + 极简纯语音副键盘**」的组合：平时打字、手写依然用 iOS 原生键盘；需要大段语音输入时，切出喷喷，说完自动 AI 润色上屏，不跳转、不污染剪贴板。

> **English Summary**: PenPen is an open-source, BYOK (Bring Your Own Key) iOS voice-only companion keyboard inspired by [`robbin/echo`](https://github.com/robbin/echo). Keep your native iOS keyboard & handwriting for daily typing, switch to PenPen for zero-jump in-place voice dictation with real-time ASR, LLM polishing, and personal vocabulary.

---

## 核心特性

- **不抢主键盘的纯语音副键盘**：纯 UIKit 零联网键盘扩展，透明底色融入系统键盘区域，支持在设置页全屏拖拽自定义竖屏高度（`200–360 pt`）。
- **隐形画中画（PiP）无麦待机 + 原地零跳转直喷**：无需常开麦克风，待机状态下在微信等任意输入框切出键盘即可后台拉起 `AVAudioEngine` 原地录音、实时识别并自动润色上屏（不污染系统剪贴板）；若待机断开则自动跳转主 App 唤醒兜底。
- **Echo 语音管线 + 双层个人词表**：沿用 [`robbin/echo`](https://github.com/robbin/echo) 的实时管线——阿里云百炼实时 ASR（`qwen3-asr-flash-realtime`）+ OpenAI 兼容 LLM 润色（默认 DeepSeek，关闭思考模式）+ 自定义个人词表 `vocab.txt`。
- **隐私与极客友好（BYOK）**：
  - 键盘扩展本身**零联网**；
  - 彻底**不落盘任何原始 WAV 录音文件**，历史页仅保留 ASR 原文与润色结果供重试；
  - 自带 API Key（仅存本机 iOS Keychain），无中间服务器、无订阅费。
- **新野兽主义 UI 与细节打磨**：
  - Expressive Neo-Brutalism 撞色视觉 + 纯 UIKit 按键物理下压回弹；
  - 支持灵动岛（Live Activity）实时展示录音与润色状态；
  - 底栏集成 `EN` 中英切换、`@` 二级菜单（内置微信 `\r` 换行不误发送）、撤回上次插入与长按连删。

---

## 模块结构

- `project.yml`：`xcodegen` 工程描述文件（运行 `xcodegen generate` 生成 `PenPen.xcodeproj`）
- `EchoCore/`：纯 Swift 本地 Package（iOS 17+ / macOS 14+），封装实时 ASR、OpenAI 兼容 LLM 润色、双层个人词表、JSONL 历史记录、Keychain 密钥存储、App Group + Darwin Notification 跨进程通信桥与单元测试
- `PenPenApp/`：主 App（SwiftUI），负责 `AVAudioEngine` 麦克风采集、隐形 PiP 后台待机、联网识别与润色、历史记录重试、个人词表编辑与设置页（含连通测试与高度调节）
- `PenPenKeyboard/`：纯语音键盘扩展（纯 UIKit、零联网），负责原地触发录音、状态预览、自动上屏、撤回与常用辅助键
- `PenPenWidget/`：WidgetKit 扩展，提供灵动岛与锁屏 Live Activity 状态显示
- `PenPenShared/`：主 App 与 Widget 共享的 Live Activity 属性和交互 Intent

---

## 真机编译与上手

### 前置条件

- macOS + Xcode 16+
- iOS 17+ 真机与付费 Apple Developer 账号（App Group 跨进程通信需要真机签名）
- [`xcodegen`](https://github.com/yonaskolb/XcodeGen)（`brew install xcodegen`）
- 阿里云百炼 API Key（用于实时语音识别）与 DeepSeek / 任意 OpenAI 兼容 API Key（用于文本润色）

### 构建步骤

1. **配置签名与标识符**
   - 在 `project.yml` 中填入你的 `DEVELOPMENT_TEAM`（或在生成工程后于 Xcode 中选择）。
   - 如果需要自定义你自己的 Bundle ID / App Group，请全局替换 `com.majunjie.penpen` 与 `group.com.majunjie.penpen`（涉及 `project.yml`、`EchoCore/Sources/EchoCore/SharedBridge.swift`、`EchoCore/Sources/EchoCore/KeychainStore.swift`、`Info.plist` 及三个 `.entitlements` 文件）。

2. **生成并打开 Xcode 工程**
   ```bash
   xcodegen generate
   open PenPen.xcodeproj
   ```

3. **确认三个 Target 的签名**
   在 Xcode 中分别检查 `PenPen`、`PenPenKeyboard`、`PenPenWidget` 三个 Target 的 `Signing & Capabilities`，确保均已选择你的 Apple Developer Team 且 App Group 处于有效状态。

4. **装机与配置**
   - 编译运行 `PenPen` 到真机；
   - 打开「喷喷」→「设置」，填入百炼 ASR Key 和 LLM Key，并点击底部按钮做一次真实连通测试；
   - 前往 iOS 系统「设置 → 通用 → 键盘 → 键盘 → 添加新键盘」添加 **喷喷**，点进去开启 **允许完全访问**（仅用于通过 App Group 与主 App 通信，键盘扩展本身不联网）。

5. **开始使用**
   - 在主 App 开启待机，或在任意输入框切到「喷喷」键盘首次唤醒；
   - 待机在线后，切到「喷喷」键盘即可**原地点击开喷 → 实时识别润色 → 自动上屏**。

---

## 运行核心单元测试

```bash
cd EchoCore && swift test
```

---

## 致谢与开源协议

- 本项目语音识别与 LLM 润色管线基于 [@robbin](https://github.com/robbin) 的开源项目 [`robbin/echo`](https://github.com/robbin/echo)（MIT License）改造，原项目协议完整保留于 [LICENSE-ECHO.txt](LICENSE-ECHO.txt)。
- 本项目代码采用 [MIT License](LICENSE) 开源，欢迎自由使用、修改与分发。
