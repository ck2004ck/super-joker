<div align="center">

<img src="game/jester.png" width="76" alt="超级小丑像素图标">

# 超级小丑 · SUPER JOKER

**十二种玩法，一张好友牌桌。**

一个人练牌，三五好友同桌。连接同一 Wi-Fi 或热点就能开房，不需要公网游戏服务器。

[**下载游戏**](https://github.com/ck2004ck/super-joker/releases/latest)　·　[玩法速查](#十二种玩法)　·　[好友联机](#好友联机)　·　[详细规则](docs/guide.md)

<img src="docs/screenshots/home.png" width="100%" alt="超级小丑首页：红蓝旋涡与原创像素小丑牌">

**1–22 人**　 ·　 **四档人机**　 ·　 **单机存档**　 ·　 **局域网混桌**

</div>

## v1.0.7 更新

- 德州开局可选初始筹码、盲注和限次补码赛。⅓ 池、半池、整池先预填本轮总额，再点「加注到」。普通手牌结束不再自动弹窗。
- 梅花用绿色、黑桃用深色；轮转时有像素牌背指引。两种象棋保留上一手路线与落点。
- 八种计分玩法可从左上角查看个人收支。单机新游戏另存一份，按日期、时间和进度选择旧局。
- 新增 Linux、Windows ARM64 和安卓模拟器包，macOS 改用 DMG。联机协议升级为 **9**，请同桌一起更新。

[按设备下载 →](#下载与安装)

## 从哪一局开始？

想和朋友一起打？四个人可以分成两队玩掼蛋，三个人可以直接开斗地主。只有两个人，也可以加两位人机凑齐一桌。所有对局只用虚拟积分。

| [![掼蛋：上家三个六，系统提示选中三个八](docs/screenshots/guandan.png)](docs/screenshots/guandan.png) | [![德州：九人翻牌圈](docs/screenshots/play.png)](docs/screenshots/play.png) |
| :---: | :---: |
| **掼蛋** · 三个六，跟三个八还是留给队友？ | **德州扑克** · 九人翻牌圈，过牌还是加注？ |
| [![十三水：自动摆牌分成三道](docs/screenshots/thirteen.png)](docs/screenshots/thirteen.png) | [![四川麻将：定缺后打出六筒](docs/screenshots/mahjong.png)](docs/screenshots/mahjong.png) |
| **十三水** · 头道高牌、中道两对、尾道三条 | **四川麻将** · 开局缺筒，优先打出手里的六筒 |

> 图片来自游戏实际运行画面。点击任一截图可看大图。

| ![中国象棋](docs/screenshots/xiangqi103.png) | ![国际象棋](docs/screenshots/chess103.png) |
| :---: | :---: |
| **中国象棋** · 同屏对弈或挑战人机 | **国际象棋** · 可选棋钟与逐步复盘 |
| ![局内图鉴](docs/screenshots/rules103.png) | ![地方麻将](docs/screenshots/regions106.png) |
| **规则** · 识别当前牌型，查看本桌玩法 | **麻将** · 搜索、收藏或加入附近房间 |

## 十二种玩法

v1.0.7 使用联机协议 9，与旧版不兼容。请同桌玩家一起更新后再开房。

在「设置 → 玩家昵称」保存最多 8 个字，单机和联机共用。留空自动编号。同桌重名按入座顺序分配，例如三个“小丑1号”会显示为“小丑1号 / 小丑2号 / 小丑3号”。重连保留原座位。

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

[![南京麻将实局：各家花数与开门小胡提示](docs/screenshots/nanjing106.png)](docs/guide.md#麻将好友房)

地方麻将、多人扩展与棋类裁决采用好友房规则，不作为比赛裁判。升级不含抢亮反主和甩牌。[查看规则差异与超时策略 →](docs/guide.md)

<details>
<summary><b>查看四季主题、玩法选择、设置和退出存档界面</b></summary>

设置 → 主题，每点一次切换一季。默认经典，可选春日花瓣、夏夜萤火、秋日枫叶和冬日飘雪。关闭动态背景或打开飞行省电时隐藏动效。

![四季背景：从左到右依次为春、夏、秋、冬](docs/screenshots/seasons.jpg)

![十二种玩法选择](docs/screenshots/games103.png)

| 画面与省电 | 单机退出 |
| :---: | :---: |
| ![设置](docs/screenshots/settings.png) | ![返回、保存或放弃本次进度](docs/screenshots/exit-choice.png) |

</details>

## 下载与安装

| 设备 | 下载 v1.0.7 | 怎么选 |
| :--- | :--- | :--- |
| Windows | [x64](https://github.com/ck2004ck/super-joker/releases/download/v1.0.7/SuperJoker-1.0.7-windows-x64.exe) · [x86](https://github.com/ck2004ck/super-joker/releases/download/v1.0.7/SuperJoker-1.0.7-windows-x86.exe) · [ARM64](https://github.com/ck2004ck/super-joker/releases/download/v1.0.7/SuperJoker-1.0.7-windows-arm64.exe) | 一般电脑选 x64，32 位选 x86，骁龙电脑选 ARM64 |
| Android 手机 | [ARM64](https://github.com/ck2004ck/super-joker/releases/download/v1.0.7/SuperJoker-1.0.7-android-arm64.apk) · [ARM32](https://github.com/ck2004ck/super-joker/releases/download/v1.0.7/SuperJoker-1.0.7-android-arm32.apk) · [通用 APK](https://github.com/ck2004ck/super-joker/releases/download/v1.0.7/SuperJoker-1.0.7-android-universal.apk) | 优先 ARM64；老款 32 位 ARM 选 ARM32。不确定就选通用 |
| Android 模拟器 | [x64](https://github.com/ck2004ck/super-joker/releases/download/v1.0.7/SuperJoker-1.0.7-android-x64.apk) · [x86](https://github.com/ck2004ck/super-joker/releases/download/v1.0.7/SuperJoker-1.0.7-android-x86.apk) | 按模拟器内部系统位数选择，通用包也含这两种架构 |
| macOS | [Apple 芯片](https://github.com/ck2004ck/super-joker/releases/download/v1.0.7/SuperJoker-1.0.7-macos-arm64.dmg) · [Intel](https://github.com/ck2004ck/super-joker/releases/download/v1.0.7/SuperJoker-1.0.7-macos-x64.dmg) · [通用 DMG](https://github.com/ck2004ck/super-joker/releases/download/v1.0.7/SuperJoker-1.0.7-macos-universal.dmg) | 打开镜像拖到「应用程序」。临时签名，未公证 |
| iPhone / iPad | [未签名 IPA](https://github.com/ck2004ck/super-joker/releases/download/v1.0.7/SuperJoker-1.0.7-ios-unsigned.ipa) · [Xcode 工程](https://github.com/ck2004ck/super-joker/releases/download/v1.0.7/SuperJoker-1.0.7-ios-xcode.zip) | 需要自行签名 |
| Linux x64 | [AppImage](https://github.com/ck2004ck/super-joker/releases/download/v1.0.7/SuperJoker-1.0.7-linux-x64.AppImage) · [deb](https://github.com/ck2004ck/super-joker/releases/download/v1.0.7/SuperJoker-1.0.7-linux-x64.deb) · [rpm](https://github.com/ck2004ck/super-joker/releases/download/v1.0.7/SuperJoker-1.0.7-linux-x64.rpm) · [tar.gz](https://github.com/ck2004ck/super-joker/releases/download/v1.0.7/SuperJoker-1.0.7-linux-x64.tar.gz) | Ubuntu / Debian 选 deb，Fedora 选 rpm；AppImage 需运行权限 |
| Linux arm64 | [AppImage](https://github.com/ck2004ck/super-joker/releases/download/v1.0.7/SuperJoker-1.0.7-linux-arm64.AppImage) · [deb](https://github.com/ck2004ck/super-joker/releases/download/v1.0.7/SuperJoker-1.0.7-linux-arm64.deb) · [rpm](https://github.com/ck2004ck/super-joker/releases/download/v1.0.7/SuperJoker-1.0.7-linux-arm64.rpm) · [tar.gz](https://github.com/ck2004ck/super-joker/releases/download/v1.0.7/SuperJoker-1.0.7-linux-arm64.tar.gz) | Ubuntu / Debian 选 deb，Fedora 选 rpm；AppImage 需运行权限 |
| Linux x86 | [tar.gz](https://github.com/ck2004ck/super-joker/releases/download/v1.0.7/SuperJoker-1.0.7-linux-x86.tar.gz) | 32 位便携包，解压后运行 super-joker |

Linux 为常见 glibc 桌面环境提供多种包格式，并未逐个验证所有发行版。便携包请保留同目录 update.sh。苹果端未完成真机验证。

**更新**：首页左下角或设置里检查更新，每日自动检查默认关闭。v1.0.7 起可跳过版本，下载可取消、重试并续传已完成的分段。签名与文件校验通过后，Windows、macOS、Linux AppImage 和便携包会尝试退出替换并重启；请放在可写目录。Android 须允许安装并确认覆盖，deb/rpm 交给系统安装器，iOS 需重新自签。旧版手机请手动下载。带 v 前缀的 Windows 和 Mac ZIP 仅为兼容旧版更新器。

## 好友联机

1. **连接网络**：所有人使用相同版本，连到同一个允许设备互访的 Wi-Fi 或热点。
2. **房主开桌**：开始游戏 → 联机游戏 → 选择玩法 → 创建并入座。
3. **朋友入座**：在「加入牌桌」选附近房间。找不到时，点房主的「地址码」复制 IP，手动直连。苹果设备请允许本地网络访问。
4. **准备开局**：客人点「准备」，房主点「开始发牌」或「开始对弈」。人不够时房主可添加人机。牌类游戏可由房主切换 1×、2×、4× 动画，行动倒计时不变。连续两次超时会开启托管，点「接管」即可回来。
5. **原房换玩法**：房主点「退出 → 回到房间」，保留连接、口令和座位。「切换玩法」只列出当前人数适用的模式。「玩法参数」可调整本桌规则；应用后全员同步，客人重新准备。
6. **同桌聊天**：房间或对局内点「聊天」，发送文字或六种像素表情。每条最多 60 字，不暂停计时。记录仅保存在本次连接的内存中。

**单机练牌**：开始游戏 → 单机游戏 → 选择玩法 → 快速开始或新游戏。棋类可切换人机与同屏双人。进度按玩法自动保存，选择「不保存退出」可恢复进桌前的进度。

---

<details>
<summary><b>开发者入口 · 本地构建、苹果端工作流与测试</b></summary>

## 构建

版本取自 game/project.godot 的 config/version。每次发布递增版本并单独递增 Android 的 version/code。所有平台输出到 dist/v版本号/，已有同名安装包时停止，避免覆盖历史。

Godot 4.4.1 项目，请打开 game/project.godot。五端共用 game/poker.gd、room.gd、table.gd。局域网发现逻辑在 game/discovery.gd。测试 discovery.gd 会使用当前电脑的真实局域网接口，运行前请关闭其他游戏实例。安卓 Wi-Fi 组播锁在 native/Link.java。局域网由房主权威处理，牌局无需在线服务。

图标源文件 game/jester.svg 由 tests/icon.gd 渲染为各平台图层，native/icon.ps1 将多尺寸图标写入临时 Windows 模板副本，保留原始模板。game/catalog.gd 是玩法目录，room.gd 负责协议版本、房主权威、托管及单机存档。牌局用 poker.gd、shedding.gd、casino.gd、tractor.gd、thirteen.gd、mahjong.gd，多副牌组合由 combo.gd 判定。

使用 PowerShell 7 运行 package.ps1。构建前将 Godot 官方 4.4.1 标准版 Windows 编辑器放进 build/tools，或者传入 -Godot 参数。将匹配的 windows_release_x86_64.exe、windows_release_x86_32.exe、windows_release_arm64.exe 和 android_release.apk 模板放在 build 下。在编辑器设置中指定 JDK 和 Android SDK。脚本使用 JDK、Android 平台 34 和 build-tools 34.0.0，使用 ANDROID_HOME 或通过 -Sdk 指定 SDK 根目录。安卓必须通过此脚本打包，以加入Wi-Fi 组播锁。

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

tests/screens.gd 与 tests/gallery.gd 可向 build 导出牌桌截图，需要图形界面。具体使用说明与未验证项目见 docs/guide.md。

</details>

[上报问题](https://github.com/ck2004ck/super-joker/issues) · [查看构建记录](https://github.com/ck2004ck/super-joker/actions) · [Godot 许可](dist/Godot-LICENSE.txt) · [第三方声明](dist/Godot-COPYRIGHT.txt)

