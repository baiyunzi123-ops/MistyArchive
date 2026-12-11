<p align="center">
  <img src="docs/icon.png" width="120" alt="MistyArchive" />
</p>

# 迷雾档案 · MistyArchive

> 校园线索推理与多结局探索 App ｜ HarmonyOS 5.0.5（API 17）｜ ArkTS + ArkUI

一桩发生在期末周的校园失窃案：断电十九分钟，竞赛源码的 U 盘消失，公告栏上多出一封匿名举报信。玩家要在天亮前走完三个场景、收集六条线索、验证证据链，最终指认一个人——指认正确与指认错误会走向两个完全不同的结局。

## 一、功能一览

| 功能 | 说明 | 实现位置 |
| --- | --- | --- |
| 三个可探索场景 | 实验楼 B402、图书馆档案室、学生会办公室，场景间可往返 | `data/StoryData.ets`、剧情页 |
| 十二个事件节点 | 每个节点 2~5 个选项，含对话、取证、对峙、指认 | `data/StoryData.ets` |
| 六条可查阅线索 | 线索分物证 / 书证 / 证言，关键证据单独标记 | 线索板 |
| 两个结局 | 真相结局 / 误判结局，由「指认对象 + 证据链是否完整」共同决定 | `StoryEngine.resolveEnding` |
| 线索真实改变剧情 | 没有门禁碎片进不了档案室；没有监控登记进不了办公室；没有台账无法摊牌 | `Require` 条件系统 |
| 线索板 | 按场景分组，未获得的线索显示"在哪里找"，已获得可查看详情 | `Index.clueView` |
| 关键状态提示 | 顶部常驻"下一步目标"，实时根据线索与标记计算 | `StoryEngine.nextHint` |
| 阶段进度 | 接案 → 取证 → 核验 → 判断 → 结案，五段进度条 + 百分比 | `StoryEngine.progress` |
| 存档与重开 | 自动存档 + 3 个手动槽，进程结束后可恢复；重开清空自动档 | `storage/SaveService.ets` |
| 断点恢复 | 启动时检测未完成档案，弹窗询问"继续 / 重新开始" | `Index.aboutToAppear` |
| 阅读设置 | 字号三档 + 关键提示开关，写入 Preferences | `storage/PrefService.ets` |

## 二、开发环境

| 项 | 版本 |
| --- | --- |
| DevEco Studio | 5.0.13.230（Windows） |
| HarmonyOS SDK | 5.0.5(17)，`compatibleSdkVersion` / `targetSdkVersion` 均为 `5.0.5(17)` |
| 语言 / 框架 | ArkTS、ArkUI（Stage 模型） |
| 测试框架 | @ohos/hypium 1.0.21（本地单测 + ohosTest） |
| 数据库 | @kit.ArkData：relationalStore（RDB）+ preferences |
| 设备类型 | phone / tablet / 2in1 |

## 三、目录结构

```
MistyArchive/
├── AppScope/
│   ├── app.json5                     # bundleName: com.example.mistyarchive
│   └── resources/base/element/string.json
├── entry/src/main/ets/
│   ├── model/GameModels.ets          # 数据模型：State / Node / Choice / Require / Effect / Clue / Ending
│   ├── data/StoryData.ets            # 剧情数据：3 场景、12 节点、6 线索、2 结局
│   ├── engine/GameStore.ets          # 运行时状态容器（@Observed）
│   ├── engine/StoryEngine.ets        # 剧情引擎：条件判定、选项执行、结局判定、下一步提示
│   ├── storage/SaveService.ets       # RDB 存档槽 + 事件日志
│   ├── storage/PrefService.ets       # Preferences 偏好
│   ├── pages/Index.ets               # 全部界面：首页/剧情/线索板/存档/结局/弹层
│   ├── entryability/EntryAbility.ets
│   └── entrybackupability/EntryBackupAbility.ets
├── entry/src/test/                   # 本地单元测试（成员 A）
│   ├── Fixtures.ets
│   ├── StoryEngine.test.ets
│   └── List.test.ets
├── entry/src/ohosTest/ets/test/      # 设备测试（成员 B）
│   ├── Persistence.test.ets
│   └── List.test.ets
└── docs/软件需求说明书.md
```

## 四、剧情结构

```
n01 案发当夜（接案）
  └─ n02 现场 B402 ──┬─ n03 门禁读卡器 → 线索 C1 门禁碎片
                     ├─ n04 林澈工位   → 线索 C2 打印纸角
                     └─ n05 林澈对话   → 线索 C5 行踪矛盾（需 C1，掉信任）
                            │
                     [需 C1] ↓
n06 档案室 ─────────┬─ n07 门禁台账   → 线索 C3 注销卡
                     ├─ n08 监控登记   → 线索 C4 陈砚提走硬盘
                     └─ n09 苏晓对话   → 线索 C6 备用 U 盘（共情才有）
                            │
                     [需 C4] ↓
n10 学生会办公室 ───┬─ n11 陈砚对峙 → 标记「已摊牌」/「被否认」
                     └─ n12 最终指认（需 ≥4 条线索）
                               ├─ 指认陈砚 + 三证齐全 → 结局 A 真相
                               ├─ 指认陈砚 + 证据不足 → 结局 B 误判
                               ├─ 指认林澈 → 结局 B 误判
                               └─ 指认苏晓 → 结局 B 误判
```

六条线索中 C1（门禁碎片）、C3（台账）、C4（监控登记）是指认陈砚的关键三证，缺一条结局就会降级。

## 五、运行方法

1. 用 DevEco Studio 打开 `MistyArchive` 目录（`File > Open`），等待 Sync 完成。
2. 配置签名：`File > Project Structure > Signing Configs`，勾选 `Automatically generate signature`（需登录华为账号）。
3. 连接真机或启动模拟器（`Device Manager` 里创建 Phone 实例），点击 Run `entry`。
4. 首次启动会直接进入首页；接案后每次选择都会写入自动存档，杀掉进程再打开会弹出"发现未完成的档案"。

命令行构建（不需要签名，产物未签名）：

```powershell
$env:DEVECO_SDK_HOME="D:\devecostudio-windows-5.0.13.230\DevEco Studio\sdk"
cd MistyArchive
& "D:\devecostudio-windows-5.0.13.230\DevEco Studio\tools\node\node.exe" `
  "D:\devecostudio-windows-5.0.13.230\DevEco Studio\tools\hvigor\bin\hvigorw.js" `
  --mode module -p product=default -p module=entry@default assembleHap --no-daemon
```

## 六、测试

### 6.1 本地单元测试（成员 A，无需设备）

DevEco 中右键 `entry/src/test/StoryEngine.test.ets` → `Run 'StoryEngineTest'`；命令行：

```powershell
& "...\node.exe" "...\hvigorw.js" --mode module -p product=default -p module=entry@default test --no-daemon
```

| 用例 | 覆盖点 | 类型 |
| --- | --- | --- |
| `engine_01_initial_state` | 初始节点、阶段、线索为 0 | 正常 |
| `engine_02_clue_unlocks_archive` | 拿到 C1 才解锁档案室入口 | 正常 |
| `engine_03_locked_choice_rejected` | 越级选择被拒绝且状态不变 | 边界 |
| `engine_04_press_lin_costs_trust` | 施压得线索、掉信任、置标记 | 正常（分支） |
| `engine_05_truth_ending` | 六线索 + 三证 → 真相结局 | 正常 |
| `engine_06_ending_downgraded` | 缺台账指认陈砚 → 降级误判 | 异常 |
| `engine_07_state_round_trip` | 快照序列化还原 + 损坏 JSON 回落 | 边界 |

实测覆盖率（`entry/.test/.../reports/index.html`）：行 76.5%，函数 64.7%。

### 6.2 设备测试（成员 B，需真机或模拟器）

`entry/src/ohosTest` → 右键 `Persistence.test.ets` → `Run`，或 `hvigor ... -p module=entry@ohosTest assembleHap` 后由 IDE 执行。

| 用例 | 覆盖点 | 类型 |
| --- | --- | --- |
| `save_01_round_trip` | 写入 1 号槽后原样读回、列表摘要正确 | 正常 |
| `save_02_overwrite_slot` | 同槽覆盖不追加、自动槽与手动槽隔离 | 边界 |
| `save_03_empty_and_invalid_slot` | 空槽返回 null；99 号槽抛错且无脏数据 | 异常 |
| `save_04_log_and_remove` | 日志倒序读回、删除槽位后变空 | 正常 |
| `save_05_preferences` | 偏好读写一致、缺省键回落默认值 | 正常 + 边界 |

自动化测试合计 12 条，两人各 5 条以上，覆盖正常、边界、异常三类。

## 七、界面截图

> 以下位置用于放置真机运行截图（启动应用后按顺序截取，PNG 放 `docs/screenshots/`）。

| 文件 | 画面 | 建议操作 |
| --- | --- | --- |
| `docs/screenshots/01-home.png` | 首页（标题 + 调查简报 + 三个入口） | 冷启动应用 |
| `docs/screenshots/02-story.png` | 剧情页（进度条、状态徽章、锁定选项） | 进入 B402 现场 |
| `docs/screenshots/03-clue.png` | 线索板（6 张卡，含未发现占位） | 拿到 2 条线索后打开线索板 |
| `docs/screenshots/04-save.png` | 存档页（自动存档 + 3 个手动槽） | 剧情页点"存档" |
| `docs/screenshots/05-ending.png` | 结局页（真相结局 + 评级） | 走完真相路线 |

## 八、录屏脚本（约 90 秒）

1. **0:00–0:10** 冷启动 → 首页，念标题"迷雾档案，三个场景、六条线索、两个结局"。
2. **0:10–0:25** 点"接受调查" → B402 现场，指出顶部进度条、线索 0/6、"下一步：检查门禁读卡器"。
3. **0:25–0:40** 检查读卡器 → 拿到线索碎片，浮层提示"获得线索"；回到现场，指出原本锁定的"去档案室"已解锁。
4. **0:40–1:00** 档案室拿台账与监控登记 → 线索板展示 4 条线索，点开关键证据看详情。
5. **1:00–1:15** 学生会办公室对峙 → 提交指认陈砚 → 进入真相结局，读出"证据链完整（3/3）· 结案评级 A"。
6. **1:15–1:30** 杀掉进程重新打开 → 弹出"发现未完成的档案"，点"继续调查"，回到断点；再演示"重开一份档案"。

录制方式：Windows 用 `Win + G`（Xbox Game Bar）或手机自带录屏；输出 MP4 放 `docs/demo.mp4`。

## 九、GitHub 协作

仓库建议名：`misty-archive`，公开仓库，初始化时不要勾选 README / .gitignore（本工程已有）。

### 9.1 成员 A（仓库所有者）

本机若未安装 Git，先装 [Git for Windows](https://git-scm.com/download/win) 或在 DevEco Studio 里 `File > Settings > Version Control > Git` 指向 git.exe。

```bash
cd MistyArchive
git init
git add .
# 先把 B 负责的两个目录从首次提交里摘出来，保证提交记录真实可追溯
git reset entry/src/main/ets/storage entry/src/ohosTest
git commit -m "feat: 初始化工程与剧情引擎（3 场景 / 12 节点 / 6 线索 / 2 结局）"
git branch -M main
git remote add origin https://github.com/<A的账号>/misty-archive.git
git push -u origin main
```

然后在 GitHub 仓库 `Settings > Collaborators` 邀请 B 的账号。

### 9.2 成员 B

```bash
git clone https://github.com/<A的账号>/misty-archive.git
cd misty-archive
git checkout -b feat/storage
```

用 DevEco Studio 打开工程，确认 `entry/src/main/ets/storage` 与 `entry/src/ohosTest` 下是自己的内容后提交：

```bash
git add entry/src/main/ets/storage entry/src/ohosTest docs/软件需求说明书.md
git commit -m "feat(storage): RDB 存档槽、Preferences 偏好与持久化测试"
git push -u origin feat/storage
```

在 GitHub 发起 Pull Request → A Review 合并。最终 `Insights > Contributors` 应出现两个人。

> 提交信息约定：`feat(engine)`、`feat(storage)`、`test(persistence)`、`docs`。禁止代提交，禁止把两人代码压在同一个提交里。

## 十、需求对照

| 课程要求 | 完成情况 |
| --- | --- |
| ArkTS/ArkUI 真实交互与业务逻辑 | 12 节点状态机 + 条件系统 + 6 条真实分支，非静态页面 |
| 核心数据持久化 | RDB 4 个槽位 + Preferences 偏好，杀进程可恢复 |
| 《软件需求说明书》入库 | `docs/软件需求说明书.md` |
| 至少 6 条自动化测试 | 12 条，覆盖正常/边界/异常，两人各 ≥5 条 |
| README 含功能、环境、截图、运行方法 | 本文档（截图位待真机补拍） |
| 真实录屏 | 脚本见第八节，`docs/demo.mp4` 待录制 |