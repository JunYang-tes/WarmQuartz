# 极光表盘 · Aurora Face

一个为 Garmin 手表打造的 Connect IQ 表盘项目：深色 AMOLED 友好界面、边缘步数目标进度环、大号时间与三栏数据（步数 / 心率 / 电量），并支持表盘设置与简体 / 繁体中文。

![Aurora Face 表盘预览](docs/preview.svg)

> 预览图使用 454 × 454 圆形屏幕示意；实际界面由 `source/AuroraView.mc` 按屏幕尺寸比例实时绘制。

## 功能特性

- **步数目标进度环**：沿屏幕边缘绘制 12 点方向起顺时针的进度弧（`drawArc`），带柔和光晕；达到目标后显示完整圆环。
- **大号时间**：24 小时制（`10:09`）或 12 小时制（`10:09` + 强调色 `AM/PM`），可选择跟随手表系统设置。
- **本地化日期**：星期以强调色高亮，后接月份与日期，跟随手表语言显示。
- **数据栏**：步数（紧凑格式 `8.4k`）、实时心率（无数据时显示 `--`）、电量百分比（≤ 20% 时变为红色提醒）。
- **可选秒数**：默认关闭以省电；开启后使用 `onPartialUpdate` 每秒只重绘秒数所在的小块裁剪区域。
- **可自定义外观**：6 种强调色、3 种背景色，支持表盘设置界面（Garmin Connect / 手表端）。
- **多语言**：英文（基础）、简体中文（`zhs`）、繁体中文（`zht`）。
- **自适应布局**：不使用固定像素布局，所有几何尺寸按屏幕短边比例计算，使用系统内置可缩放字体，兼容圆形与矩形屏幕（如 vívoactive、Venu Sq 2、Venu X1）。
- **省电与安全**：低功耗模式下每分钟整屏刷新一次；`WatchFaceDelegate.onPowerBudgetExceeded` 超出功耗预算时自动关闭秒数的局部分更新；所有传感器数据均做空值保护。

## 目录结构

```text
.
├── manifest.xml                  # Connect IQ 应用清单：应用 ID、入口、目标设备、语言
├── monkey.jungle                 # 构建配置（指向 manifest.xml）
├── Makefile                      # 常用构建命令封装
├── source/
│   ├── AuroraApp.mc              # Application.AppBase 入口，返回视图与委托
│   ├── AuroraDelegate.mc         # WatchFaceDelegate：处理局部分更新功耗预算
│   └── AuroraView.mc             # 表盘视图：布局、绘制、设置读取、数据获取
├── resources/                    # 默认资源（英文）
│   ├── strings/strings.xml       # 应用名、设置项、界面标签
│   ├── settings/properties.xml   # 设置项默认值
│   ├── settings/settings.xml     # 表盘设置界面定义（分组 + 列表/开关）
│   └── drawables/
│       ├── drawables.xml
│       └── launcher_icon.svg     # 启动器 / 应用商店图标
├── resources-zhs/strings.xml     # 简体中文翻译
├── resources-zht/strings.xml     # 繁体中文翻译
├── scripts/
│   ├── lib.sh                    # SDK 自动探测、开发者密钥生成
│   ├── build.sh                  # monkeyc 编译封装
│   └── run.sh                    # 编译并在模拟器中运行（monkeydo）
├── docs/preview.svg              # README 预览图
├── .vscode/                      # Monkey C 扩展的推荐配置与调试启动项
├── .gitignore
└── README.md
```

## 环境要求

| 依赖 | 说明 |
| --- | --- |
| Garmin Connect IQ SDK | 已使用 **9.3.1** 验证。安装 SDK Manager 后下载 SDK；`monkeyc` / `monkeydo` 位于 SDK 的 `bin/` 目录。 |
| Java | 编译器需要 PATH 中有 JRE/JDK（本机验证环境为 OpenJDK 21）。 |
| openssl | 仅用于首次自动生成开发者签名密钥（也可自行提供 `.der` 密钥）。 |
| 设备定义（可选） | 运行模拟器或编译真机 `.prg` 前，需在 SDK Manager 中登录 Garmin 账号并下载对应设备（Devices）。仅做语法/类型检查时不需要。 |
| VS Code + Monkey C 扩展（可选） | 用于 IDE 内编译与断点调试；`.vscode/` 已提供推荐配置。 |

## 快速开始

在项目根目录执行：

```bash
# 1. 生成开发者签名密钥（若不存在）并做严格类型检查编译
make build
# 或直接调用脚本
./scripts/build.sh
```

- 脚本按以下顺序自动查找 SDK：`--sdk` / `make SDK=...` → `$CONNECTIQ_HOME` → `$CONNECTIQ_SDK` → `~/.Garmin/ConnectIQ/Sdk` → `~/.Garmin/ConnectIQ/Sdks/*`（Linux）→ `~/Library/Application Support/Garmin/ConnectIQ/Sdks/*`（macOS）。
- 若未找到，显式指定：

  ```bash
  make build SDK=/path/to/connectiq-sdk
  # 或
  CONNECTIQ_HOME=/path/to/connectiq-sdk make build
  ```

- 首次构建会自动用 openssl 生成 `developer_key.pem`（私钥）与 `developer_key.der`（签名密钥）。两者已被 `.gitignore` 忽略，请勿提交或泄露。
- 默认使用 `-l 3`（严格类型检查）和 `-w`（显示警告），输出到 `bin/AuroraFace.prg`。

> **说明**：不指定设备（`--device` / `DEVICE=`）时，`monkeyc` 使用 SDK 的隐式默认目标完成编译，足以验证语法、类型与资源。若 SDK 中尚未下载设备定义，会出现 `Invalid device id found in the application manifest` 警告，这是缺少设备文件导致的，安装设备定义后即消失。

## 在模拟器中运行

先在 Connect IQ SDK Manager 中登录 Garmin 开发者账号并下载目标设备定义，然后：

```bash
make run DEVICE=fenix7
# 等价于
./scripts/run.sh fenix7
# 或直接：
./scripts/build.sh --device fenix7
$CONNECTIQ_HOME/bin/monkeydo bin/AuroraFace.prg fenix7
```

`make run` 会先以 `--device fenix7` 编译；若 Connect IQ 模拟器尚未运行，会自动在后台启动它，等待就绪后再调用 `monkeydo` 加载表盘。若报 `Invalid device id specified` / 未知设备，请确认该设备已在 SDK Manager 中安装，并确认设备 ID 拼写（见 `manifest.xml` 中的 `iq:product id`）。

也可以手动分两步启动（`monkeydo` 只负责推送，**不会**自己启动模拟器）：

```bash
# 终端 1：启动模拟器（保持运行）
~/.Garmin/ConnectIQ/Sdks/9.3.1/bin/simulator &

# 终端 2：编译并加载表盘
make run DEVICE=fenix7
```

> 若出现 `Unable to connect to simulator`，说明模拟器没有运行或还没启动完成；重新执行 `make run`（脚本会自动启动）或先手动运行上面的 `simulator` 命令。

## 安装到真实手表

1. 使用目标设备的 ID 编译发布版：

   ```bash
   ./scripts/build.sh --device fenix7 --release
   # 或
   make build DEVICE=fenix7 RELEASE=1
   ```

   `.prg` 与设备型号绑定，不同设备需分别编译。

2. 用 USB 数据线连接手表，确认已开启 MTP 文件传输（部分型号需在手表设置中开启）。
3. 将 `bin/AuroraFace.prg` 复制到手表存储的 `GARMIN/APPS/` 目录（macOS 通常在 `/Volumes/GARMIN/APPS/`，Windows 通常在 `E:\GARMIN\APPS\`）。
4. 断开连接，在手表上进入表盘列表选择 **Aurora Face**（中文系统显示为 **极光表盘**）。
5. 若手表上已存在旧版本，覆盖同名 `.prg` 后重启或重新选择表盘即可。

## 表盘设置

在 Garmin Connect 应用（设备 → 表盘 → Aurora Face → 设置）或手表端表盘设置中可修改以下选项，保存后表盘会通过 `onSettingsChanged()` 立即重绘：

| 设置项 | 属性 ID | 默认值 | 可选值 |
| --- | --- | --- | --- |
| 时间格式 | `TimeFormat` | `0` 跟随手表 | `0` 跟随手表；`1` 24 小时制；`2` 12 小时制 |
| 显示秒数 | `ShowSeconds` | `false` | 开 / 关（开启后每秒局部刷新，略增耗电） |
| 显示数据栏 | `ShowStats` | `true` | 开 / 关（关闭后隐藏分隔线与步数 / 心率 / 电量三栏） |
| 强调色 | `AccentColor` | `0x2DE2C5` 极光 | 极光 `0x2DE2C5`、冰川 `0x7AA2FF`、紫罗兰 `0xB388FF`、日落 `0xFF8A65`、玫瑰 `0xFF6FB5`、青柠 `0xB2FF59` |
| 背景颜色 | `BackgroundColor` | `0x000000` 纯黑 | 纯黑 `0x000000`、午夜蓝 `0x0B1220`、炭灰 `0x141414` |

实现说明：

- 默认值定义在 `resources/settings/properties.xml`，设置界面定义在 `resources/settings/settings.xml`。
- 表盘代码通过 `Application.Properties.getValue()` 读取设置；次级文字、轨道、光晕、分隔线等颜色由强调色与背景色按比例混合生成，保证任意配色协调统一。
- 增加新颜色只需在 `settings.xml` 增加 `<listEntry>`，并在三个 `strings.xml` 中补充对应标签。

## 设备兼容性

`manifest.xml` 已列出 59 款设备，涵盖：

- **fēnix**：fēnix 7 / 7S / 7X、7 Pro 系列（含 Wi-Fi 版）、fēnix 8（43 / 47 / 51 mm Solar、47 mm Pro）、fēnix 9 与 9 Pro 系列；
- **epix**：epix (Gen 2)、epix Pro 42 / 47 / 51 mm；
- **Enduro / Instinct / MARQ**：Enduro 3 / 4、Instinct 3 AMOLED 45 / 50 mm、MARQ (Gen 2)、MARQ Aviator、MARQ 3；
- **Forerunner**：165 / 170 / 255 / 265 / 570 / 70 / 955 / 965 / 970 系列；
- **Venu / vívoactive**：Venu 2 系列、Venu 3 / 3S、Venu 4 41 / 45 mm、Venu Sq 2、Venu X1、vívoactive 5 / 6。

`minApiLevel` 为 `3.2.0`。界面全部基于 `dc.getWidth() / dc.getHeight()` 与屏幕短边比例计算，使用 `Graphics.FONT_*` 系统字体，圆形与矩形屏幕均可正常显示。若需增删设备，编辑 `manifest.xml` 的 `<iq:products>` 即可（设备 ID 必须与 SDK 中的设备定义一致）。

## 省电设计说明

- 低功耗（息屏）状态下，系统每分钟调用一次 `onUpdate()` 整屏重绘；`onEnterSleep()` 会标记休眠并隐藏秒数。
- 秒数默认关闭。开启后，`onPartialUpdate(dc)` 只在唤醒状态下运行：先用 `dc.setClip()` 限定在时间下方的秒数小块区域，填充内层光晕底色，仅重绘秒数文本，再 `dc.clearClip()`。该裁剪区完全位于内层光晕圆内，不会产生残影。
- `AuroraDelegate.onPowerBudgetExceeded()` 收到功耗超限通知时调用 `turnPartialUpdatesOff()`，立即停用秒数的局部分更新，避免持续耗电。
- 步数、心率、电量读取均有空值 / 无效值判断，不依赖后台服务或网络权限；`manifest.xml` 中权限为空。

## 常用命令

| 命令 | 作用 |
| --- | --- |
| `make build` | 默认目标：严格类型检查编译（SDK 默认目标），输出 `bin/AuroraFace.prg` |
| `make build DEVICE=fenix7` | 为指定设备编译（需要设备定义） |
| `make build DEVICE=fenix7 RELEASE=1` | 为指定设备编译发布版 |
| `make key` | 仅在缺失时生成开发者密钥 |
| `make run DEVICE=fenix7` | 为设备编译并在模拟器运行 |
| `make clean` | 删除 `bin/`（不会删除开发者密钥） |
| `make help` | 显示可用目标与变量 |

`Makefile` 变量：`SDK`（SDK 目录）、`OUT`（输出路径，默认 `bin/AuroraFace.prg`）、`KEY`（签名密钥，默认 `developer_key.der`）、`DEVICE`（默认 `fenix7`）、`TYPE_CHECK`（默认 `3`）、`RELEASE`（`1` 开启发布模式）。

`scripts/build.sh` 支持 `--sdk`、`--device`、`--out`、`--key`、`--type-check`、`--release`、`--key-only`、`--clean`、`-h`。

## 使用 VS Code 开发（可选）

1. 安装 Garmin 官方的 **Monkey C** 扩展，并确保已安装 Connect IQ SDK 与所需设备定义。
2. 在项目根目录执行 `make key` 生成 `developer_key.der`（`.vscode/settings.json` 已指向 `${workspaceFolder}/developer_key.der`）。
3. 用 VS Code 打开本目录，按 `F5` 选择 “Run Aurora Face (simulator)”，按提示选择目标设备即可编译并在模拟器调试；`.vscode/settings.json` 已启用严格类型检查与编译警告。

## 自定义指南

- **修改布局比例**：见 `source/AuroraView.mc` 的 `onLayout()`，所有位置由 `_radius` 的百分比派生（如 `_timeY = _cy - pct(_radius, 5)`），调整百分比即可整体移动元素。
- **修改时间 / 秒数字体**：`drawTime()`、`drawSeconds()` 中替换 `Graphics.FONT_LARGE` / `Graphics.FONT_XTINY` 即可。
- **修改进度环**：`drawActivityRing()` 使用 `getStepProgress()` 的步数 / 目标步数比例；若想改用活动分钟数或卡路里，可替换数据源并保持返回 `0.0 ~ 1.0` 的 `Float`。
- **修改步数格式**：`formatSteps()` 控制 `8.4k` 之类的紧凑显示；改为完整数字只需返回 `steps.toString()`。
- **新增设置项**：在 `properties.xml` 添加默认值，在 `settings.xml` 添加控件，在 `AuroraView.loadSettings()` 中读取，并在三个 `strings.xml` 添加标签。
- **新增语言**：复制 `resources-zhs/strings.xml` 为对应语言目录（如 `resources-jpn/strings.xml`），在 `manifest.xml` 的 `<iq:languages>` 中追加语言代码（如 `jpn`）。

## 常见问题

**`Connect IQ SDK not found`**
设置 `CONNECTIQ_HOME` 环境变量、使用 `make SDK=/path/to/sdk` 或 `./scripts/build.sh --sdk /path/to/sdk`。注意 SDK 目录应包含 `bin/monkeyc`。

**`Invalid device id specified: 'fenix7'` / 无法运行模拟器**
当前 SDK 缺少设备定义。打开 SDK Manager，登录 Garmin 开发者账号，在 Devices 中下载目标设备后重试（设备定义通常保存在 `~/.Garmin/ConnectIQ/Devices/`）。仅做编译检查可去掉 `DEVICE`（`make build`），无需设备定义。

**`Unable to connect to simulator`**
`monkeydo` 要求模拟器已经运行，它只负责把 `.prg` 推送到模拟器。`make run` 现在会自动启动模拟器并等待就绪；若仍失败，请在带图形界面的终端中手动启动 `~/.Garmin/ConnectIQ/Sdks/9.3.1/bin/simulator`，再执行 `make run DEVICE=<设备>`。

**构建时出现大量 `Invalid device id found in the application manifest` 警告**
同上：SDK 中没有设备定义时，`monkeyc` 无法校验 `<iq:product>` ID，会对每个产品给出警告。这些 ID 均来自 SDK 的 `resources/device-reference`，安装设备定义后警告消失，不影响当前 `.prg` 的生成。

**`openssl is required to generate a developer key`**
安装 openssl，或使用已有密钥：`./scripts/build.sh --key /path/to/your_key.der`（同时会跳过自动生成）。

**修改设置后表盘没有变化**
确认设置保存在 Garmin Connect 或手表端已同步；`AuroraApp.onSettingsChanged()` 会调用 `WatchUi.requestUpdate()` 立即重绘。首次设置后若表盘处于息屏状态，需唤醒后才会看到更新。

**安装到手表后找不到表盘**
确认 `.prg` 是为该手表型号单独编译的，并已放入 `GARMIN/APPS/`；重启手表后在表盘列表中选择 **Aurora Face / 极光表盘**。

**验证范围说明**
本项目使用 Connect IQ SDK 9.3.1 完成了 `-l 3` 严格类型检查与资源编译，并已在 Forerunner 255（`fr255`）模拟器中加载运行验证；真机安装未测试。
