# AGENTS.md

本文件面向在此仓库工作的编码代理 / 开发者，记录项目约定与常用命令。

## 项目概览

- **项目**：Aurora Face（极光表盘），Garmin Connect IQ 表盘
- **语言**：Monkey C（`source/*.mc`），配置 `manifest.xml` + `monkey.jungle`
- **入口**：`AuroraApp`（`source/AuroraApp.mc`）→ `AuroraView`（`source/AuroraView.mc`）+ `AuroraDelegate`（`source/AuroraDelegate.mc`）
- **界面**：全部代码绘制（无 layout XML），按屏幕短边比例自适应圆形 / 矩形屏幕
- **资源**：英文基础 `resources/`，简体 `resources-zhs/`，繁体 `resources-zht/`
- **设置项**：`resources/settings/properties.xml`（默认值）、`resources/settings/settings.xml`（设置界面）
- **当前状态**：工作目录不是 git 仓库；`bin/`、`developer_key.*` 已由 `.gitignore` 忽略

## 本机环境（重要）

- **Connect IQ SDK 9.3.1**：`~/.Garmin/ConnectIQ/Sdks/9.3.1`（持久路径，**不要放到 `/tmp` 下**）
  - 编译器：`~/.Garmin/ConnectIQ/Sdks/9.3.1/bin/monkeyc`
  - 模拟器程序：`~/.Garmin/ConnectIQ/Sdks/9.3.1/bin/simulator`
  - 推送工具：`~/.Garmin/ConnectIQ/Sdks/9.3.1/bin/monkeydo`（只推送，不启动模拟器）
- **SDK Manager**：`~/.Garmin/ConnectIQ/sdkmanager/bin/sdkmanager`（GUI，用于登录 Garmin 账号下载设备定义）
- **开发者密钥**：`./developer_key.der` / `./developer_key.pem`（已生成，`make build` 缺失时也会自动用 openssl 生成；**切勿提交**）
- **设备定义**：已安装 `fr255`、`fr255m` 到 `~/.Garmin/ConnectIQ/Devices/`。未安装的设备 ID 在 `monkeyc -d <device>` / `monkeydo` 时会报 `Invalid device id specified`；仅做编译检查时**不要加 `-d`**。
  - 其他型号需在 SDK Manager 的 Devices 标签下载。
  - `make run DEVICE=<id>` 会自动启动模拟器（若未运行）并等待其控制端口就绪；`monkeydo` 单独调用前必须先运行 `simulator`。
- **Java**：OpenJDK 21（`monkeyc` 需要 PATH 中有 Java）
- **openssl**：用于生成开发者密钥

脚本会按顺序自动查找 SDK：`--sdk` / `make SDK=...` → `$CONNECTIQ_HOME` → `$CONNECTIQ_SDK` → `~/.Garmin/ConnectIQ/Sdk` → `~/.Garmin/ConnectIQ/Sdks/*` → macOS 对应目录。当前环境直接运行 `make build` 即可自动命中 `~/.Garmin/ConnectIQ/Sdks/9.3.1`。

## 常用命令

```bash
# 语法 / 类型检查编译（不指定设备，SDK 默认目标），输出 bin/AuroraFace.prg
make build

# 仅生成开发者密钥（已存在则跳过）
make key

# 为指定设备编译（需先安装设备定义）
make build DEVICE=fenix7

# 为指定设备编译发布版（用于真机安装）
make build DEVICE=fenix7 RELEASE=1

# 为指定设备编译并在模拟器运行（需先安装设备定义）
make run DEVICE=fenix7

# 清理构建产物（只删 bin/，不会删开发者密钥）
make clean

# 查看 make 目标与变量
make help
```

直接调用脚本（等价且支持更多参数）：

```bash
./scripts/build.sh                                  # 默认 -l 3 严格类型检查 -w
./scripts/build.sh --device fenix7 --release        # 指定设备发布版
./scripts/build.sh --sdk /path/to/sdk --out bin/X.prg --key /path/to/key.der --type-check 3
./scripts/build.sh --key-only                       # 仅确保密钥存在
./scripts/build.sh --clean                          # 删除 bin/
./scripts/run.sh fenix7                             # 编译并运行模拟器
```

手动调用编译器（不使用脚本时）：

```bash
~/.Garmin/ConnectIQ/Sdks/9.3.1/bin/monkeyc \
  -f monkey.jungle -o bin/AuroraFace.prg -y developer_key.der -l 3 -w

# 指定设备（需要设备定义）
~/.Garmin/ConnectIQ/Sdks/9.3.1/bin/monkeyc \
  -f monkey.jungle -o bin/AuroraFace.prg -y developer_key.der -l 3 -w -d fenix7

# 模拟器（monkeydo 只推送，需先启动 simulator；make run 会自动处理）
~/.Garmin/ConnectIQ/Sdks/9.3.1/bin/simulator &
~/.Garmin/ConnectIQ/Sdks/9.3.1/bin/monkeydo bin/AuroraFace.prg fr255
```

`Makefile` 变量：`SDK`、`OUT`（默认 `bin/AuroraFace.prg`）、`KEY`（默认 `developer_key.der`）、`DEVICE`（默认 `fenix7`）、`TYPE_CHECK`（默认 `3`）、`RELEASE`（`1` 开启发布模式）。

## 构建 / 验证注意事项

- **预期警告**：未安装设备定义时，构建会输出多条 `Invalid device id found in the application manifest: '...'`，这是 `monkeyc` 无法校验设备 ID 导致的，属正常现象；产品 ID 均对照过 SDK 的 `resources/device-reference`。不要因为该警告删除 `manifest.xml` 中的产品。
- **验证标准**：运行 `make build`，忽略上述设备 ID 警告后应输出 `BUILD SUCCESSFUL` 且退出码为 0；默认开启 `-l 3` 严格类型检查。
- **修改资源后检查**：`settings.xml` / `manifest.xml` 中引用的每个 `@Strings.X` 必须在 `resources/strings/strings.xml`、`resources-zhs/strings.xml`、`resources-zht/strings.xml` 三处都存在；属性 ID 必须在 `properties.xml` 中定义。
- **权限**：表盘不需要任何权限，`<iq:permissions/>` 保持为空。
- **Monkey C 类型要点**：
  - `Number` 与 `Float` 严格区分：`pct()` 的百分比参数必须是整数；`drawArc` 角度用 `Float`。
  - `dc.drawText` 的 justification 直接传 `Graphics.TEXT_JUSTIFY_* | Graphics.TEXT_JUSTIFY_VCENTER`，不要经过 `Number` 类型的辅助函数参数。
  - `Gregorian.Info.day_of_week` / `.month` 在 `FORMAT_MEDIUM` 下需 `as String`；`steps`、`stepGoal`、`currentHeartRate` 可能为 `null`，必须判空。

## 代码结构速查

| 文件 | 作用 |
| --- | --- |
| `source/AuroraApp.mc` | `AppBase` 入口；`getInitialView()` 返回视图与委托；`onSettingsChanged()` 触发重绘 |
| `source/AuroraDelegate.mc` | `WatchFaceDelegate`；`onPowerBudgetExceeded()` 调用 `view.turnPartialUpdatesOff()` |
| `source/AuroraView.mc` | 布局、绘制（进度环、日期、时间、秒数、数据栏）、设置读取、数据读取 |
| `resources/settings/properties.xml` | 设置默认值：`TimeFormat`、`ShowSeconds`、`ShowStats`、`AccentColor`、`BackgroundColor` |
| `resources/settings/settings.xml` | 设置界面（Display / Appearance 分组） |
| `resources/strings/strings.xml` | 英文基础字符串（缺失翻译时回退） |
| `resources-zhs/strings.xml` / `resources-zht/strings.xml` | 简 / 繁中文翻译，已在 `manifest.xml` 的 `<iq:languages>` 注册 |
| `resources/drawables/launcher_icon.svg` | 启动器图标（纯填充 SVG，避免依赖 stroke / 渐变） |
| `scripts/lib.sh` | SDK 探测 `find_sdk()`、密钥生成 `ensure_key()` |
| `scripts/build.sh` / `scripts/run.sh` | 构建 / 模拟器运行封装 |
| `docs/preview.svg` | README 预览图（非 Garmin 资源） |

## 新增设备 / 语言 / 设置项

- **设备**：在 `manifest.xml` 的 `<iq:products>` 中追加 `<iq:product id="..."/>`，ID 可从 SDK `resources/device-reference/` 或 SDK Manager 中确认。
- **语言**：复制 `resources-zhs/strings.xml` 到 `resources-<code>/strings.xml` 并翻译，然后在 `manifest.xml` 的 `<iq:languages>` 中追加 `<iq:language><code></iq:language>`。
- **设置项**：`properties.xml` 加默认值 → `settings.xml` 加控件 → `AuroraView.loadSettings()` 读取 → 三个 `strings.xml` 加标签。

## 省电约束（改动绘制逻辑时保持）

- 低功耗模式每分钟仅一次 `onUpdate()` 整屏重绘；休眠时 `_isAwake = false` 不绘制秒数。
- `onPartialUpdate()` 只在 `_isAwake && _partialUpdatesAllowed && _showSeconds` 时执行，且仅用 `dc.setClip()` 重绘秒数小块（裁剪区完全位于内层光晕圆内，用光晕底色填充后重绘秒数再 `dc.clearClip()`）。
- 收到 `onPowerBudgetExceeded` 后必须停用局部更新。
- 秒数默认关闭。

## 项目内 Skills（Connect IQ / SDK 经验沉淀）

`.opencode/skills/` 下沉淀了本工程用到的 Connect IQ SDK 经验，后续改动表盘或排查构建问题前先按需加载：

- `.opencode/skills/garmin-connectiq-sdk/SKILL.md`：本机 SDK 路径与文档/示例/设备定义查找方法、`monkeyc`/`monkeydo`/模拟器构建流程、manifest 与设备 ID、Monkey C `-l 3` 严格类型检查要点。
- `.opencode/skills/garmin-connectiq-watchface/SKILL.md`：表盘入口与委托、`onUpdate`/`onPartialUpdate` 生命周期与省电约束、设置项与多语言资源、圆形/矩形自适应布局约定与验证清单。
- `.opencode/skills/garmin-connectiq-apis/SKILL.md`：Weather / ActivityMonitor / Activity / System / Gregorian 数据接口字段、空值与单位处理、天气状态码表、`Graphics.Dc` 绘制/字体/多边形/圆弧/裁剪 API。
