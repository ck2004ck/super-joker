<div align="center">

<img src="game/jester.png" width="112" alt="超级小丑像素图标">

# 超级小丑 · Super Joker

**两个人下棋，三个人斗地主，四个人打掼蛋。**

把扑克、麻将和象棋装进一张像素牌桌。<br>
一个人可以离线练习，朋友连上同一个 Wi-Fi 或热点就能一起玩。

[![GitHub Stars](https://img.shields.io/github/stars/ck2004ck/super-joker?style=flat-square&logo=github&color=e9a526)](https://github.com/ck2004ck/super-joker/stargazers)
[![累计下载](https://img.shields.io/github/downloads/ck2004ck/super-joker/total?style=flat-square&label=下载&color=167d71)](https://github.com/ck2004ck/super-joker/releases)
[![玩法](https://img.shields.io/badge/玩法-12_种-2878bd?style=flat-square)](#玩法一览)
[![人数](https://img.shields.io/badge/人数-1–22_人-d85245?style=flat-square)](#玩法一览)

<sub>Windows　·　Android　·　macOS　·　iOS　·　Linux</sub>

<a href="https://github.com/ck2004ck/super-joker/releases/latest"><img alt="下载游戏" src="https://img.shields.io/badge/下载游戏-d2453e?style=for-the-badge&logo=github&logoColor=white" height="38"></a>
<a href="#快速开局"><img alt="快速开局" src="https://img.shields.io/badge/快速开局-216da8?style=for-the-badge" height="38"></a>
<a href="docs/guide.md"><img alt="玩法指南" src="https://img.shields.io/badge/玩法指南-137666?style=for-the-badge" height="38"></a>

<br>

<img src="docs/screenshots/hero.png" width="100%" alt="超级小丑主界面，夏夜萤火环绕着像素扑克牌、麻将、棋子、筹码和骰子">

<sub>游戏实机画面 · 夏夜萤火　｜　简体中文 / English　｜　仅使用虚拟积分</sub>

</div>

## 快速开局

**[下载超级小丑 →](https://github.com/ck2004ck/super-joker/releases/latest)**　在下载页按设备选择安装包。安卓不确定架构就选通用 APK，Mac 不确定芯片就选通用 DMG。

| 一个人练习 | 和朋友同桌 |
| :--- | :--- |
| 开始游戏 → 单机游戏 → 选择玩法 | 开始游戏 → 联机游戏 → 选择玩法 |
| 选好人机难度和人数，新开一局或继续存档。 | 房主创建牌桌，好友在附近列表选桌、准备，房主开局。 |
| 存档可以改名、置顶。误删后有 10 秒可以撤销。 | 人不够就补人机。换玩法时，房主点「退出 → 回到房间」，大家不用重新加入。 |

<details>
<summary><b>安装包怎么选？</b></summary>

| 设备 | 推荐选择 |
| :--- | :--- |
| Windows | 常见电脑选 x64，32 位选 x86，ARM 电脑选 ARM64。 |
| Android | 手机优先 ARM64，老设备可选 ARM32，模拟器看系统位数选 x64 或 x86。 |
| macOS | M 系列选 ARM64，Intel 选 x64。打开 DMG，拖入「应用程序」。应用采用临时签名，未经公证。 |
| iPhone / iPad | IPA 需自行签名，也提供 Xcode 工程。首次联机请允许本地网络访问。 |
| Linux | Ubuntu / Debian 选 DEB，Fedora 选 RPM，也提供 AppImage 和便携包。32 位选 x86 便携包。 |

首页或设置里可检查更新。应用内下载支持并行分段、暂停续传和失败重试。安卓需确认覆盖安装，iOS 更新后需要重新自签。Linux 面向常见 glibc 桌面环境，未逐一验证所有发行版。

</details>

**查看战绩**　选好玩法后，点开局设置页左下角的「历史战绩」。各玩法分开统计，德州可回放手牌，麻将可查胡牌明细，两种象棋都能逐步复盘。

## 牌桌一览

| [![掼蛋：上家三个六，系统提示选中三个八](docs/screenshots/guandan.png)](docs/screenshots/guandan.png) | [![德州：九人翻牌圈](docs/screenshots/play.png)](docs/screenshots/play.png) |
| :---: | :---: |
| **掼蛋** · 三个六，跟三个八还是留给队友？ | **德州扑克** · 九人翻牌圈，过牌还是加注？ |
| [![十三水：自动摆牌分成三道](docs/screenshots/thirteen.png)](docs/screenshots/thirteen.png) | [![四川麻将：定缺后打出六筒](docs/screenshots/mahjong.png)](docs/screenshots/mahjong.png) |
| **十三水** · 头道高牌、中道两对、尾道三条 | **四川麻将** · 开局缺筒，优先打出手里的六筒 |
| ![中国象棋](docs/screenshots/xiangqi103.png) | ![国际象棋](docs/screenshots/chess103.png) |
| **中国象棋** · 同屏对弈或挑战人机 | **国际象棋** · 可选棋钟与逐步复盘 |

## 好友联机

同桌请使用相同版本，连接允许设备互访的 Wi-Fi 或热点。iPhone 和 iPad 之间使用 Bonjour 发现房间，首次联机时请允许「本地网络」。跨平台找不到房间时，手动输入房主 IP，安卓也可扫房主的「地址码」。对局中能发文字和表情，随时点「规则」（德州为「菜单 → 规则」）查牌型或本桌约定。

| ![掉线提示与座位保护倒计时](docs/screenshots/offline108.png) | ![德州锦标赛领奖台](docs/screenshots/podium108.png) |
| :---: | :---: |
| **联机** · 原座重连，离线状态一眼可见 | **锦标赛** · 赛后查看名次和虚拟奖励 |

- **掉线重连**：座位显示离线状态，断线端自动重试三次。非棋类有 15 秒保护；双棋按棋钟计时，不自动走子。
- **德州牌桌**：可选现金桌或锦标赛，支持只读观战、暂停投票和房主转让。赛后按场次回放手牌，查看盈亏曲线。

## 玩法一览

| 玩法 | 人数 | 这一局怎么玩 |
| :--- | :---: | :--- |
| ♠ 德州扑克 | 1–22 | 默认单桌锦标赛，现金桌可选对庄。13 种桌规，人数取决于牌库；只用虚拟筹码。 |
| ♥ 掼蛋 | 4、6、8 | 隔位组队，红桃级牌可配牌。四人经典桌自动进还贡，扩展桌免贡。 |
| 三人斗地主 | 3 | 叫分争地主，拿三张底牌，一打二。地主先出完，或任一农民先出完即胜。 |
| 多人斗地主 | 4–6 | 双副牌、一打三至一打五，按人数留 8、8、6 张底牌。 |
| ♦ 炸金花 | 2–17 | 每人三张，看牌后跟注成本翻倍，选择对手比牌淘汰。 |
| 跑得快 | 3–6 | 每人 16、13、10 或 8 张，下家报单时须出最大单牌。 |
| ♣ 升级 / 拖拉机 | 4、6、8 | 隔位组队，分别扣 8、6、4 张底。闲家抓满 80 分换庄。 |
| 十三水 | 2–8 | 依次摆成 3、5、5 张。五人起双副牌，允许五同。 |
| 21 点 | 1–11 | 争取接近 21 点且不爆牌。可停牌、要牌、加倍或分牌，庄家 17 点停牌。 |
| 麻将 | 4 | 12 桌：国标常用番、南京、杭州、重庆、四川三桌、广东两桌、长沙、湖南红中、哈尔滨。 |
| 中国象棋 | 2 | 红先黑后，将死或困毙取胜。 |
| 国际象棋 | 2 | 支持易位、升变、吃过路兵，逼和判平。 |

地方麻将、多人扩展与棋类裁决采用好友房规则，不作为比赛裁判。升级不含抢亮反主和甩牌。[查看规则差异与超时策略 →](docs/guide.md)

<details>
<summary><b>更多实机画面 · 地方麻将、规则图鉴与四季主题</b></summary>

[![南京麻将实局：各家花数与开门小胡提示](docs/screenshots/nanjing106.png)](docs/guide.md#麻将好友房)

| 局内图鉴 | 地方麻将 |
| :---: | :---: |
| ![局内图鉴](docs/screenshots/rules103.png) | ![地方麻将](docs/screenshots/regions106.png) |
| **规则** · 识别当前牌型，查看本桌玩法 | **麻将** · 搜索、收藏或加入附近房间 |

设置 → 更换背景，可选经典桌布、月照青山、暮港灯火、极光雪岭，或从设备选择自己的图片。自选图片仅保存在本机。对局中点「设置」也能调整背景、皮肤、闪光、声音和移动端震动。

设置 → 主题，每点一次切换一季。默认经典，可选春日花瓣、夏夜萤火、秋日枫叶和冬日飘雪。关闭动态背景或打开飞行省电时隐藏动效。

设置 → 皮肤工坊，给扑克、麻将和两种棋自由搭配经典、翡翠、星夜、琥珀、冰晶五套外观。可以预览牌背与棋盘、切换双色或四色牌，也可以调低或关闭闪光。麻将开局的双骰动画只作展示，不改变规则。

![四季背景：从左到右依次为春、夏、秋、冬](docs/screenshots/seasons.jpg)

![十二种玩法选择](docs/screenshots/games103.png)

| 画面与省电 | 单机退出 |
| :---: | :---: |
| ![设置](docs/screenshots/settings.png) | ![返回、保存或放弃本次进度](docs/screenshots/exit-choice.png) |

</details>

---

<details>
<summary><b>开发者入口 · 本地构建、苹果端工作流与测试</b></summary>

## 构建

版本取自 game/project.godot 的 config/version。每次发布递增版本并单独递增 Android 的 version/code。所有平台输出到 dist/v版本号/，已有同名安装包时停止，避免覆盖历史。

Godot 4.4.1 项目，请打开 game/project.godot。五端共用 game/poker.gd、room.gd、table.gd。局域网发现逻辑在 game/discovery.gd。测试 discovery.gd 会使用当前电脑的真实局域网接口，运行前请关闭其他游戏实例。安卓 Wi-Fi 组播锁在 native/Link.java。局域网由房主权威处理，牌局无需在线服务。

图标源文件 game/jester.svg 由 tests/icon.gd 渲染为各平台图层，native/icon.ps1 将多尺寸图标写入临时 Windows 模板副本，保留原始模板。game/catalog.gd 是玩法目录，room.gd 负责协议版本、房主权威、托管及单机存档。牌局用 poker.gd、shedding.gd、casino.gd、tractor.gd、thirteen.gd、mahjong.gd，多副牌组合由 combo.gd 判定。

使用 PowerShell 7 运行 package.ps1。构建前将 Godot 官方 4.4.1 标准版 Windows 编辑器放进 build/tools，或者传入 -Godot 参数。将匹配的 windows_release_x86_64.exe、windows_release_x86_32.exe、windows_release_arm64.exe 和 android_release.apk 模板放在 build 下。在编辑器设置中指定 JDK 和 Android SDK。脚本使用 JDK、Android 平台 34 和 build-tools 34.0.0，使用 ANDROID_HOME 或通过 -Sdk 指定 SDK 根目录。安卓必须通过此脚本打包，以加入 Wi-Fi 组播锁、扫码与更新助手。首次构建从 Maven Central 下载 ZXing Core 3.5.3，并校验 SHA-256；[第三方声明](native/ZXing-NOTICE.txt)。

脚本会在 build 下生成本机签名文件 superholdem.p12 和 signing.xml。后者由当前 Windows 用户凭据保护，升级需保留两者及原 Windows 用户环境。源码压缩包排除了私钥、签名凭据和引擎。重新生成证书后不能直接覆盖安装以前的签名版本。

在 GitHub Actions 选择 Apple builds → Run workflow，选择 both、ios 或 macos。固定 macos-15、Xcode 16.4 和 Godot 4.4.1，校验下载后运行测试。macOS 为临时签名的 Universal、Intel 和 Apple Silicon 应用；iOS 为未签名真机 IPA 及 Xcode 工程。UNSIGNED00 只用于无签名导出，使用自己的团队和证书签名。手动运行只生成构建产物。Linux builds 支持 Ubuntu 构建。推送版本标签前需准备对应 Release 草稿，标签任务会将 Apple 和 Linux 包附到草稿，不会自动公开。在 Mac 本地配置同版本 Godot 和导出模板后，设置 GODOT 为编辑器可执行文件路径，运行 bash native/apple.sh。

更新发布：Windows 构建脚本使用 .NET Framework 编译独立助手，Mac 助手由 Xcode 的 Swift 工具链编译（macOS 11+）。所有安装包齐备后，由发布者运行 `native/manifest.ps1 -Notes '更新摘要'` 生成签名的 update.json，和安装包一起发布。签名私钥仅在本机 build/update-signing.dpapi，保留原用户的加密备份，切勿提交。自行发行须修改 game/updates.gd 的发布源并使用自己的密钥对。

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
    godot --headless --path game --script ../tests/journal.gd
    node tests/transfer.mjs godot

tests/screens.gd 与 tests/gallery.gd 可向 build 导出牌桌截图，需要图形界面。具体使用说明与未验证项目见 docs/guide.md。

</details>

[上报问题](https://github.com/ck2004ck/super-joker/issues) · [查看构建记录](https://github.com/ck2004ck/super-joker/actions) · [Godot 许可](dist/Godot-LICENSE.txt) · [第三方声明](dist/Godot-COPYRIGHT.txt)

