# 超级小丑 · Super Joker

单机与同一 Wi-Fi 下的多人牌桌，无需在线游戏服务器。含十种玩法（部分为简化规则），仅虚拟积分。v1.0.1 增加退出时撤销本次进度、版本目录以及苹果平台构建。

[使用说明与规则](docs/guide.md) · [版本下载](https://github.com/ck2004ck/super-joker/releases) · [苹果端构建](.github/workflows/apple.yml)

## 构建

版本取自 game/project.godot 的 config/version。每次发布递增版本并单独递增 Android 的 version/code。所有平台输出到 dist/v版本号/，已有同名安装包时停止，避免覆盖历史。

Godot 4.4.1 项目，请打开 game/project.godot。Windows x64 和安卓共用 game/poker.gd、room.gd、table.gd。局域网发现逻辑在 game/discovery.gd。测试 discovery.gd 会使用当前电脑的真实局域网接口，运行前请关闭其他游戏实例。安卓 Wi-Fi 组播锁和经典蓝牙桥接代码在 native/Link.java，使用已配对设备上的 RFCOMM。局域网由房主权威处理，牌局无需在线服务。

图标源文件 game/jester.svg 由 tests/icon.gd 渲染为各平台图层，native/icon.ps1 将多尺寸图标写入临时 Windows 模板副本，保留原始模板。game/catalog.gd 是玩法目录，room.gd 负责协议版本、房主权威、托管及单机存档。牌局用 poker.gd、shedding.gd、casino.gd、tractor.gd、thirteen.gd、mahjong.gd，多副牌组合由 combo.gd 判定。

使用 PowerShell 7 运行 package.ps1。构建前将 Godot 官方 4.4.1 标准版 Windows 编辑器放进 build/tools，或者传入 -Godot 参数。将匹配的 windows_release_x86_64.exe 和 android_release.apk 模板放在 build 下。在编辑器设置中指定 JDK 和 Android SDK。脚本使用 JDK、Android 平台 34 和 build-tools 34.0.0，使用 ANDROID_HOME 或通过 -Sdk 指定 SDK 根目录。安卓必须通过此脚本打包，以加入蓝牙 Java 类。

脚本会在 build 下生成本机签名文件 superholdem.p12 和 signing.xml。后者由当前 Windows 用户凭据保护，升级需保留两者及原 Windows 用户环境。源码压缩包排除了私钥、签名凭据和引擎。重新生成证书后不能直接覆盖安装以前的签名版本。

在 GitHub Actions 选择 Apple builds → Run workflow，选择 both、ios 或 macos。固定 macos-15、Xcode 16.4 和 Godot 4.4.1，校验下载后运行测试。macOS 为临时签名 Universal 应用；iOS 为未签名真机 IPA 及 Xcode 工程。UNSIGNED00 只用于无签名导出，使用自己的团队和证书签名。工作流只上传构建产物，不自动发布或提交商店。在 Mac 本地配置同版本 Godot 和导出模板后，设置 GODOT 为编辑器可执行文件路径，运行 bash native/apple.sh。

本仓库尚未为自有源码指定开源许可证。Godot 引擎授权与第三方声明见 dist/Godot-LICENSE.txt 与 dist/Godot-COPYRIGHT.txt。公开仓库不包含私钥和证书。

## 测试

在工程根目录执行以下命令，godot 指编辑器控制台程序。测试需逐个运行以释放房间端口。

    godot --headless --path game --script ../tests/check.gd
    godot --headless --path game --script ../tests/lan.gd
    godot --headless --path game --script ../tests/discovery.gd
    godot --headless --path game --script ../tests/multi.gd
    godot --headless --path game --script ../tests/robots.gd

    godot --headless --path game --script ../tests/variants.gd
    godot --headless --path game --script ../tests/timeout.gd
    godot --headless --path game --script ../tests/table_net.gd
    godot --headless --path game --script ../tests/saves.gd

tests/screens.gd 可向 build 导出模拟牌桌图片，需开启图形界面。具体使用说明与未验证项目见 docs/guide.md。
