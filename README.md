# MacMonitor · 桌面监控

[English](README.en.md) · [MIT 许可证](LICENSE)

在 Mac 桌面上查看 CPU、GPU、内存和上下行网速。卡片留在桌面层，打开其他窗口就能盖住它。应用使用 SwiftUI、AppKit 和 IOKit，不占用 Dock 或菜单栏。

**[下载 MacMonitor 1.0.0 安装包（DMG）](https://github.com/Hungmuk/MacMonitor/releases/download/v1.0.0/MacMonitor-1.0.0-arm64.dmg)** · [所有版本](https://github.com/Hungmuk/MacMonitor/releases)

适用于 Apple Silicon（M 系列）Mac，需 macOS 14 或更高版本。安装无需 Xcode。

<p align="center">
  <img src="docs/images/card.png" width="340" alt="默认卡片，显示 CPU 和 GPU 曲线、内存占用和实时网速">
  &nbsp;&nbsp;
  <img src="docs/images/compact.png" width="260" alt="缩小卡片后自动精简标签">
</p>

图片由应用界面使用固定示例数据生成。界面语言为简体中文。

## 安装和首次打开

1. 打开下载的 DMG，将左侧的「桌面监控」拖到右侧的「应用程序」文件夹。如果已有旧版，先右键点击桌面卡片并退出。
2. 推出磁盘映像，从「应用程序」打开「桌面监控」。显示桌面即可看到右上角的卡片。应用没有 Dock 或菜单栏图标。
3. 右键点击卡片打开「组件设置」。在「通用」中可开启登录自启。

**首次打开提示**　本版采用本机临时签名，未使用 Apple Developer ID 签名，也未经 Apple 公证。如果 macOS 提示无法验证开发者，请先核对下载来源和[校验值](https://github.com/Hungmuk/MacMonitor/releases/download/v1.0.0/MacMonitor-1.0.0-arm64.dmg.sha256)。仅在确认可信后，根据 [Apple 的说明](https://support.apple.com/zh-cn/102445)到「系统设置 → 隐私与安全性」选择「仍要打开」。如果系统提示应用已损坏或包含恶意软件，请停止安装。

## 从源码运行

需要 Apple Silicon Mac 和包含 Swift 编译器的 Xcode 命令行工具。最低部署目标为 macOS 14，在 M4 Pro 上完成实机测试。不同机型和系统版本支持的传感器会有差异。

1. 在 GitHub 上选择 **Code → Download ZIP**，解压后在终端中进入项目目录。也可运行下方的 Git 命令克隆仓库。
2. 如果还没有命令行工具，运行 `xcode-select --install`，等待安装完成。
3. 如果已经解压 ZIP，可跳过下方前两行。

```sh
git clone https://github.com/Hungmuk/MacMonitor.git
cd MacMonitor
./build.sh
open "build/桌面监控.app"
```

编译应用本身无需第三方软件包。制作安装包请参阅[打包说明](Packaging/README.md)。

## 怎么用

| 操作 | 功能 |
| --- | --- |
| 拖动卡片 | 在桌面移动，自动记住位置 |
| 拖动右下角 | 调整宽度，高度随内容变化 |
| 双击 | 查看核类型、内存压力、压缩与交换空间、本次累计流量等 |
| 右键或 Control 点按 | 打开设置、锁定位置或退出 |
| 重新打开正在运行的应用 | 找回设置窗口 |

在「监测项目」中拖动排列顺序，按需打开温度、风扇、功耗和磁盘。每项可单独选择显示形式。相邻的 CPU 和 GPU 会并排显示。外观支持主题、底色浓度、字号和玻璃效果，旧系统会使用模糊背景。

<details>
<summary>查看全部八个模块</summary>

<img src="docs/images/extended.png" width="340" alt="开启温度、风扇、整机与 GPU 功耗以及磁盘容量的卡片">

</details>

## 数据与限制

- 采样间隔可选 1、2、5 秒。曲线在内存中保留最近约 60 秒。应用不上传监测数据，不读取电池状态。只有偏好和卡片位置会保存到本机。
- CPU 使用率来自各核非空闲时间。性能核和能效核的分组依赖逻辑核心排列。GPU 使用率取自驱动，频率为活跃时段的加权平均值。
- 已用内存为估算值，可能与活动监视器略有差异。内存按 1024 进制计算，网速和磁盘按 1000 进制计算。
- 自动网速模式汇总物理接口的收发字节，包含局域网流量，排除回环和 VPN 隧道接口。切换网卡或重启应用会重新累计。磁盘容量针对用户目录所在卷，读写速度汇总块设备。
- 温度是所选探头中的最高值。硬件扩展依赖未公开的 SMC 和 IOReport 接口，仅做读取。系统升级后部分指标可能失效。整机功耗包含其他硬件，不能当作芯片功耗。CPU 独立功耗在测试机上未返回有效增量。
- 「—」表示正在采样或数据不可用。风扇停转时显示 0。开启更多传感器会增加开销，可降低采样频率。

## 开发和验证

```sh
./test.sh
./test.sh --preview
```

第一条运行布局、配置和数值格式测试。第二条还会使用固定数据重建预览图，需要当前用户具有图形会话。

在可读取硬件的 Mac 上，可运行以下实机自检。它会短暂打开应用窗口，在构建目录保存界面快照，并打印本机读数。报告问题前请先检查输出中的个人信息。

```sh
cd build
"./桌面监控.app/Contents/MacOS/MacMonitor" --verify
```

欢迎提交其他 Apple Silicon 机型的兼容性反馈。请提供芯片型号、系统版本、复现步骤和预期结果，避免附带序列号、用户名或完整系统报告。
