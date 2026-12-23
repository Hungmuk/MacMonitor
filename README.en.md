# MacMonitor

[简体中文](README.md) · [MIT license](LICENSE)

A SwiftUI and AppKit desktop monitor for Apple Silicon Macs. It shows CPU, GPU, memory and network throughput on a resizable card underneath regular windows. There is no Dock or menu bar icon. The app interface is in Simplified Chinese.

**[Download MacMonitor 1.0.0 for Mac (DMG)](https://github.com/Hungmuk/MacMonitor/releases/download/v1.0.0/MacMonitor-1.0.0-arm64.dmg)** · [All releases](https://github.com/Hungmuk/MacMonitor/releases)

For Apple Silicon Macs running macOS 14 or later. No Xcode required to install.

<p align="center">
  <img src="docs/images/card.png" width="340" alt="CPU and GPU history, memory usage and network rates">
  &nbsp;&nbsp;
  <img src="docs/images/compact.png" width="260" alt="Compact desktop card">
</p>

Previews use fixed sample values. [View the full eight-module layout](docs/images/extended.png).

## Install

1. Quit any older copy from the card’s context menu. Open the DMG and drag **桌面监控** into **Applications**.
2. Eject the disk image and launch **桌面监控** from Applications. Show the desktop to find the card at the top right. There is no Dock or menu bar icon.
3. Right-click the card to open settings. Launch at login is optional under 通用.

**First launch** · This build is ad hoc signed and has no Apple Developer ID signature or notarization. If macOS cannot verify the developer, check the source and [SHA-256 checksum](https://github.com/Hungmuk/MacMonitor/releases/download/v1.0.0/MacMonitor-1.0.0-arm64.dmg.sha256). Only if you trust the app, follow [Apple’s instructions](https://support.apple.com/en-us/102445) for **System Settings → Privacy & Security → Open Anyway**. Stop if macOS reports damage or malware.

## Build from source

The deployment target is macOS 14 on Apple Silicon. Hardware sampling was tested on an M4 Pro. Install Apple's Command Line Tools with `xcode-select --install` if needed. Clone and build with the following commands. If you downloaded a ZIP, open its extracted directory in Terminal and skip the first two lines.

```sh
git clone https://github.com/Hungmuk/MacMonitor.git
cd MacMonitor
./build.sh
open "build/桌面监控.app"
```

The app has no third-party package dependencies. See [packaging instructions](Packaging/README.md) to create the DMG.

## Controls

- Drag the card to move it. Drag the lower-right corner to resize.
- Double-click for live details. Right-click for settings (组件设置), position lock or quit (退出桌面监控). Reopening the app also shows settings.
- In 监测项目, reorder and toggle modules or change their presentation. Temperature, fans, power and disk are optional. Use 外观 for styling and 通用 for network interfaces and 1, 2 or 5 second updates.

## Privacy and hardware support

Readings stay on the device. Only preferences and position persist. History covers up to 60 seconds. The app does not monitor the battery. Network totals reset on restart or interface change. Automatic mode sums physical interfaces, including LAN traffic, and excludes loopback and VPN tunnels.

Memory usage is an estimate. CPU cluster grouping depends on logical core order. GPU frequency is weighted over active states. Temperature shows the peak of selected probes. Optional metrics use undocumented read-only SMC and IOReport interfaces that may vary by OS or chipset. Whole-system power includes other hardware. Separate CPU power was unavailable on the test machine. A dash indicates missing data or a pending sample.

## Verification

Run `./test.sh` for layout, preferences and formatting tests. Use `./test.sh --preview` in a graphical session to regenerate previews. For the hardware smoke test, run `"./桌面监控.app/Contents/MacOS/MacMonitor" --verify` from the build directory. It opens temporary windows, prints live readings and saves window snapshots. Review output before sharing it.

Compatibility reports are welcome. Include the chip family, macOS version and steps to reproduce. Remove serial numbers, account names and personal data.
