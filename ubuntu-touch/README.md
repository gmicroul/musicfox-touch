# MusicFox for Ubuntu Touch

独立的 Ubuntu Touch 打包入口，应用 ID 为 `musicfox.gmicroul`。
它复用 `app/` 中的 API、播放队列、歌词、封面缓存、频谱与界面源码，
使用 `luneos/generate-sources.py --platform ubuntu-touch` 生成无 Sailfish 依赖的 QtQuick 界面。
Sailfish RPM 和 LuneOS IPK 的源码、包名与构建入口保持不变。

## 目标平台

- 默认 framework：`ubuntu-touch-26.04-1.x`（Qt 5.15.18，AppArmor policy `2604.1`）。
- 需要 Clickable 8.10+ 和 Docker。
- 使用共享 Qt5 `QMediaPlayer`，不依赖 LuneOS 的 Qt6 播放器。
- 26.04 的 Clickable 镜像自带 Qt 5.15 开发包、CMake、Python 3 和 Go 1.23，
  因此不需要在构建时再安装系统依赖；Go daemon 使用镜像内的 Go 1.23 编译。

## 构建

安装 Clickable 8.10+ 后，在仓库根目录运行：

```bash
clickable build --arch arm64
```

`clickable.yaml` 会让 Clickable：

1. 在 `ubuntu-touch/build/daemon/` 编译 aarch64/armhf 的 `musicfox-daemon`；
2. 从共享 `app/` 生成 Ubuntu Touch QML 与 C++ 适配源码；
3. 使用 Qt 5.15 编译程序并打包 `.click`。

包输出位于 `ubuntu-touch/build/aarch64-linux-gnu/`（armhf 对应其他 triplet）。
也可用 `--arch armhf` 构建 32 位包；不支持 `--arch all`，因为包含原生二进制。

daemon 直接放在 Click 包根目录，不使用 `libexec/` 等子目录。26.04 的 GNU tar
在旧内核上会通过 `openat2` 打开子目录，而部分 Ubuntu Touch 设备内核不支持该调用，
会导致安装/解包报 `Function not implemented`。

当前官方 26.04 镜像中的 `click-reviewers-tools` 尚未包含 26.04 framework 和
AppArmor policy 元数据，自动 review 会误报 `unsupported framework`。构建时可加
`--skip-review`；镜像内 `dpkg-deb -x`、离屏 smoke/search 检查均正常。

## 安装与诊断

设备通过 SSH 或 ADB 连接后：

```bash
clickable uninstall
clickable install --arch arm64
clickable launch
```

如果设备上已有旧的 `0.5.0` 或更早的包，先卸载再安装；旧包残留的 24.04
AppArmor policy 也会影响音频播放。当前包版本为 `0.5.2`，安装后桌面图标应为
`kitty-dark.png` 原图，而不是绿色播放按钮。

应用启动时由 `NeteaseApi` 通过 `QProcess` 启动包内的 `musicfox-daemon`，不使用系统中的其他 daemon。
应用只声明 `networking` 和 `audio` 两个 common AppArmor policy group。

离屏启动检查：

```bash
APP=/opt/click.ubuntu.com/musicfox.gmicroul/0.5.2/musicfox-touch
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software "$APP" --smoke-test
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software "$APP" --test-search 海阔天空
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software "$APP" --test-song-url 3362265838
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software "$APP" --test-audio 3362265838
```

`--test-song-url` 只验证取播放地址；`--test-audio` 会真正加载该地址并在检测到
播放进度后退出。`3362265838` 是免费歌曲，适合做端到端检查。

网易云对 `fee == 1` 的 VIP / 版权受限歌曲返回 `code -110` 和空 URL，未登录或
非会员无法取得播放地址；界面会隐藏这些歌曲。搜索 `海阔天空` 时原版结果大多
属于这一类，只剩免费翻唱可播放。这是上游版权/账号限制，不是 26.04 音频后端故障。

Ubuntu Touch 使用 AAL/media-hub 后端时，`setMedia()` 之后立即调用 `play()` 可能被
忽略，表现为界面显示播放中但进度停在 `0:00`。`0.5.2` 起播放器会在媒体进入
`Loaded`/`Buffered` 状态时再次调用 `play()`，并在开始出声前以 750ms 间隔重试，
同时把音频角色设为 `MusicRole`。`--test-audio` 也不再由 C++ 和 QML 重复加载同一首歌。

## 打包验证

```bash
python3 -m unittest discover -s ubuntu-touch/tests -p 'test_*.py'
```

测试检查生成界面不包含 Sailfish/MPRIS、daemon 路径、manifest、AppArmor 和 desktop 文件。

2026-12-10 已在 Clickable 8.10.0 与官方 `ubuntu-touch-26.04-1.x` arm64 镜像中完成构建：

- 产物：`ubuntu-touch/build/aarch64-linux-gnu/musicfox.gmicroul_0.5.2_arm64.click`（约 6.2 MB，SHA-256 `117059101aba507ac8c04877c06ec002a733f934818738810663c7dd0599fc7e`）。
- 镜像内安装成功，AppArmor policy 为 `2604.1`，daemon 位于包根目录。
- 在镜像内离屏运行 `--smoke-test`、`--test-search 海阔天空`、`--test-song-url 3362265838`
  和 `--test-audio 3362265838` 均成功（Qt 5.15.18，PulseAudio null sink）。
- 桌面图标使用原有 `app/qml/kitty-dark.png`，不再使用绿色播放按钮占位图。
- 尚未在 Ubuntu Touch 26.04 真机上安装验证 0.5.2；0.5.1 已在真机安装，但 AAL/media-hub 下播放进度停留在 0。

## 当前范围

- 暂未接入 Ubuntu Touch 的锁屏/系统媒体控制与 MPRIS；界面和播放功能独立可用。
- 频谱通过 `pactl`/`parec` 探测 monitor source；被 AppArmor 限制时会静默降级，不影响播放。
- 默认只针对 26.04。24.04 需要改回 `ubuntu-touch-24.04-1.x` 并重新验证；20.04 需要兼容的 Qt 5.12/Go 工具链。
