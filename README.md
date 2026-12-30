<p align="center">
  <img src="docs/icon.png" width="120" alt="MistyArchive" />
</p>

# 迷雾档案 · MistyArchive

> 校园线索推理与多结局探索 App ｜ HarmonyOS 5.0.5（API 17）｜ ArkTS + ArkUI（Stage 模型）

一桩发生在期末周的校园失窃案：断电十九分钟，竞赛源码的 U 盘消失，公告栏上多出一封匿名举报信。玩家要在天亮前走完三个场景、收集六条线索、验证证据链，最终指认一个人——指认正确与指认错误会走向两个完全不同的结局。

- 仓库：<https://github.com/baiyunzi123-ops/MistyArchive>
- 包名：`com.example.mistyarchive`，版本 `1.0.0`
- 选题主题：迷雾档案（校园线索推理 / 多结局探索）

---

## 1. 项目概述

### 1.1 基本信息

| 项目要素 | 填写内容 |
| --- | --- |
| 作品名称 | 迷雾档案（MistyArchive） |
| 指定主题 | 迷雾档案：校园线索推理与多结局探索 |
| 平台 / 模型 | HarmonyOS，Stage 模型，ArkTS / ArkUI |
| 开发环境 | DevEco Studio 5.0.13.230（Windows） |
| SDK 版本 | HarmonyOS SDK 5.0.5.165，API 17；`compatibleSdkVersion` / `targetSdkVersion` 均为 `5.0.5(17)` |
| 设备类型 | phone / tablet / 2in1 |
| 测试框架 | @ohos/hypium 1.0.21、@ohos/hamock 1.0.0 |
| 数据持久化 | @kit.ArkData：relationalStore（RDB）+ preferences |
| 仓库链接 | <https://github.com/baiyunzi123-ops/MistyArchive> |

> 个人姓名、学号、GitHub 账号等信息以学习通答案与本人 Commit 记录为准，本说明不再重复填写。

### 1.2 项目简介

应用面向需要体验剧情推理的用户：玩家扮演学生权益调查员，受委托人所托在截止提交前调查一起校园失窃案。用户通过选择对话、在场景中取证、查阅线索板、比对关键证据来推进调查，最终对嫌疑人作出指认；应用根据「指认对象 + 证据链完整度」判定进入真相结局或误判结局。

核心体验围绕一条完整业务链路展开：接案 → 现场取证 → 交叉核验 → 对质 → 最终指认 → 结案。线索不是装饰：缺少门禁碎片进不了档案室，缺少监控登记进不了学生会办公室，关键三证缺一就会导致结局降级。

### 1.3 需求完成情况

| 需求 / 功能 | 完成情况 | 实现位置 |
| --- | --- | --- |
| 三个可探索场景 | 已实现：实验楼 B402、图书馆档案室、学生会办公室，场景间可往返 | `data/StoryData.ets`、剧情页 |
| 剧情事件节点 | 已实现：12 个事件节点，29 个选项，含对话、取证、对峙、指认 | `data/StoryData.ets` |
| 六条可查阅线索 | 已实现：分物证 / 书证 / 证言，关键证据单独标记，线索板按场景分组 | `data/StoryData.ets`、线索板 |
| 两个结局 | 已实现：真相结局 / 误判结局，由「指认对象 + 证据链是否完整」共同决定 | `engine/StoryEngine.ets` |
| 线索条件驱动剧情 | 已实现：无对应线索 / 标记时相关选项锁定并给出条件提示 | `Require` 条件系统、`StoryEngine.meets` |
| 关键状态提示 | 已实现：顶部常驻「下一步目标」，按线索与标记实时计算 | `StoryEngine.nextHint` |
| 阶段进度 | 已实现：接案 → 现场取证 → 交叉核验 → 提交判断 → 结案，五段进度与百分比 | `StoryEngine.progress` |
| 自动 + 手动存档 | 已实现：自动档占用 0 号槽，1~3 号为手动槽；RDB 为主、Preferences 兜底双写 | `storage/SaveService.ets` |
| 断点恢复 | 已实现：启动时检测未完成档案，弹窗询问「继续 / 重新开始」 | `pages/Index.ets#aboutToAppear`、`continueCase` |
| 阅读设置 | 已实现：字号三档 + 关键提示开关，写入 Preferences | `storage/PrefService.ets` |
| 单元测试 | 已实现：本地引擎测试 7 条，设备持久化测试 5 条，覆盖正常 / 边界 / 异常 | `entry/src/test`、`entry/src/ohosTest` |

尚未实现 / 可后续补充：真机运行截图、自动化截图与演示视频；更多角色对话分支与旁证结局。

### 1.4 需求设计要素映射

开发前已完成《软件需求说明书》，写明选题功能、模块、数据模型、接口、分工、测试和验收方式，保存于仓库 `docs/软件需求说明书.md`。本 README 与说明书各要素的对应关系如下：

| 需求设计要素 | 本说明对应位置 | 需求说明书章节 |
| --- | --- | --- |
| 选题功能 | 1.3 需求完成情况 | 第 3 节 功能需求（FR-01 ~ FR-16） |
| 模块划分 | 2.2 模块划分 | 第 5 节 模块设计 |
| 数据模型 | 3.2 数据设计 | 6.4 GameState、第 5 节模块职责 |
| 接口设计 | 3.3 接口设计 | 第 6 节 接口设计 |
| 分工与集成 | 2.3 分工说明 | 第 7 节 分工与集成约定 |
| 测试 | 第 5 章 模块测试 | 第 8 节 测试 |
| 验收方式 | 5.4 验收清单 | 第 9 节 验收 |

---

## 2. 系统架构

### 2.1 整体架构

应用按「页面层 — 引擎层 — 模型层 — 持久化层」分层，业务规则与界面解耦，引擎与模型不依赖 UI 和系统 API，可在本地单元测试中直接构造运行。

```
┌──────────────────────────────────────────────────────────┐
│ 页面层  pages/Index.ets                                     │
│  @State 镜像状态、路由切换、弹窗、Toast、线索板、存档页、结局页 │
├──────────────────────────────────────────────────────────┤
│ 引擎层  engine/StoryEngine.ets  engine/GameStore.ets        │
│  条件判定、选项执行、效果应用、结局判定、下一步提示、运行时状态 │
├──────────────────────────────────────────────────────────┤
│ 模型层  model/GameModels.ets  data/StoryData.ets            │
│  数据模型 / 常量 / 状态快照；静态剧情数据（场景、节点、线索、结局）│
├──────────────────────────────────────────────────────────┤
│ 持久化层  storage/SaveService.ets  storage/PrefService.ets  │
│  RDB 存档槽 + 事件日志；Preferences 兜底与偏好设置           │
└──────────────────────────────────────────────────────────┘
```

**典型操作链路（以「接案后去读卡器取证」为例）：**

1. 页面调用 `StoryEngine.choose(choiceId)`，引擎在当前节点的选项中查找目标选项；
2. `meets(Require)` 依据当前线索、标记、线索数、信任值判断选项是否解锁；
3. 条件满足后应用 `Effect`（获得线索 / 增减信任 / 写入标记 / 推进阶段），更新 `GameStore` 运行时状态；
4. 页面通过 `syncNode()` 把引擎当前节点 / 场景同步到组件 `@State` 镜像，触发剧情页重渲染；
5. 每次选择后 `autoSave()` 对 `GameState` 快照做持久化，写入自动存档槽并记录事件日志。

### 2.2 模块划分

| 模块 | 主要职责 | 输入 → 输出 | 源码位置 |
| --- | --- | --- | --- |
| 数据模型 | 定义场景、节点、选项、线索、结局、条件、效果、状态快照等结构与常量 | 剧情数据 → 类型安全的模型对象 | `model/GameModels.ets` |
| 剧情数据 | 静态配置 3 场景、12 节点、6 线索、2 结局及其条件与效果 | 无 → 场景 / 节点 / 线索 / 结局列表 | `data/StoryData.ets` |
| 运行时状态容器 | `@Observed` 单一数据源，保存线索、标记、阶段、信任值、时间线等；数组整体替换以保证状态可感知 | 状态变更 → 可被 UI 观察的运行时状态 | `engine/GameStore.ets` |
| 剧情引擎 | 索引剧情数据；判断条件、执行选项、应用效果、判定结局、生成下一步提示；不依赖 UI | 选项 ID / 当前状态 → 选择结果、结局、提示 | `engine/StoryEngine.ets` |
| 存档服务 | RDB 存档槽（主）+ Preferences 兜底（双写），事件日志，槽位摘要与删除 | `GameState` 快照 / 槽位号 → 存档记录 / 摘要 / 恢复状态 | `storage/SaveService.ets` |
| 偏好服务 | Preferences 读写字号、提示开关、最近存档时间、启动次数，缺省键回落默认值 | 偏好键 / 值 → 持久化偏好 | `storage/PrefService.ets` |
| 页面与交互 | 全部界面：首页、剧情页、线索板、存档页、结局页与各类弹层；负责初始化服务、自动存档与断点恢复 | 用户操作 → 界面状态更新与持久化 | `pages/Index.ets` |
| 入口 Ability | 创建主窗口并加载 `pages/Index`，不承载业务逻辑 | Ability 生命周期 → 首页加载 | `entryability/EntryAbility.ets` |
| 备份 Ability | 系统备份 / 恢复回调，仅记录日志，不读写业务存档 | 系统回调 → 日志 | `entrybackupability/EntryBackupAbility.ets` |

### 2.3 分工说明

- **成员 A：模型与剧情引擎。** 负责数据模型、条件 / 效果系统、剧情引擎（线索解锁、选项执行、结局判定、下一步提示）与本地单元测试；对应 `model/`、`engine/StoryEngine.ets`、`entry/src/test`。
- **成员 B：持久化与界面流程。** 负责 RDB 存档槽、Preferences 偏好与兜底双写、页面路由与自动存档 / 断点恢复流程，以及设备侧持久化测试；对应 `storage/`、`pages/Index.ets`、`entry/src/ohosTest`。

分工边界、接口约定与提交约定详见需求说明书第 7 节；成员姓名 / 学号以学习通答案与 Commit 记录为准。

---

## 3. 模块设计

### 3.1 功能设计

核心业务是一条由条件驱动的状态机：阶段从「接案」推进到「结案」，节点与选项是否可访问由线索和标记决定，最终指认把状态机推入某个结局。

**业务流程：**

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

**关键规则：**

- 条件 `Require` 支持：必备线索 `cluesAll`、任一即可 `cluesAny`、必备标记 `flagsAll`、排除标记 `flagsNone`、线索数下限 `cluesMin`、信任值下限 `trustMin`。
- 效果 `Effect` 类型：获得线索 `clue`、增减信任 `trust`、写入标记 `flag`、推进阶段 `stage`、指向结局 `ending`。
- 结局判定：指认对象为陈砚且三证齐全时进入真相结局；其余情况进入误判结局；旁证线索与对峙标记会追加结局段落，信任值影响结案评级。

### 3.2 数据设计

| 类 / 数据对象 | 关键字段与类型 | 业务含义 | 存储与读取方式 |
| --- | --- | --- | --- |
| `GameState` | `nodeId:string`、`sceneId:string`、`stage:number`、`trust:number`、`clues:string[]`、`flags:string[]`、`endingId:string`、`choiceCount:number`、`timeline:string[]` | 运行时完整状态，持久化与恢复都围绕它做快照 / 还原 | `toJson()` / `fromJson()` 序列化为 JSON 快照 |
| `StateDTO` | 上述字段的可选类型 | 反序列化时的字段校验结构，缺失或类型异常回落默认值 | 由 `GameState.fromJson` 解析 |
| `EventNode` | `id`、`sceneId`、`title`、`speaker`、`body`、`require:Require`、`onEnter:Effect[]`、`choices:Choice[]`、`stageAfter:number` | 一个可交互的剧情片段 | 静态数据，`StoryData.buildNodes()` 提供 |
| `Choice` | `id`、`label`、`detail`、`nextId`、`require:Require`、`effects:Effect[]`、`tone:string` | 选项；`tone` 用于界面区分语气 | 静态数据，挂在节点下 |
| `Clue` | `id`、`title`、`category`、`place`、`summary`、`detail`、`keyEvidence:boolean` | 可查阅线索，`keyEvidence` 标记关键三证 | 静态数据，`StoryData.buildClues()` 提供 |
| `Ending` | `id`、`title`、`badge`、`tone`、`subtitle`、`paragraphs:string[]`、`verdict:string` | 结局正文与评级结论 | 静态数据，引擎按证据链拼装段落 |
| `SlotInfo` | `slot:number`、`stage:number`、`trust:number`、`clueCount:number`、`endingId:string`、`summary:string`、`updatedAt:number`、`empty:boolean` | 存档槽摘要，供存档页列表直接展示 | 由 `SaveService` 读取 RDB / 兜底后组装 |
| 存档表 `t_save` | `slot`、`payload`(JSON)、`stage`、`trust`、`clue_count`、`ending_id`、`summary`、`updated_at` | 存档槽主记录，冗余字段便于列表展示 | RDB `misty_archive.db`，`slot` 主键，冲突覆盖 |
| 日志表 `t_log` | `slot`、`content`、`created_at` | 调查时间线事件 | RDB，按 `created_at` 倒序读取 |
| 偏好库 | `font_scale`、`show_hint`、`last_auto_save_at`、`open_count` | 字号、提示开关、最近存档时间、启动次数 | Preferences `misty_prefs`；兜底存档库 `misty_save_fallback` |

### 3.3 接口设计

| 接口 / 方法 | 输入参数 | 返回值 | 异常 / 边界处理 |
| --- | --- | --- | --- |
| `StoryEngine.meets(req: Require)` | 条件对象 | `boolean` | 逐条校验线索 / 标记 / 线索数 / 信任值；任一不满足即锁定 |
| `StoryEngine.choose(choiceId: string)` | 选项 ID | `ChooseResult`（`ok`、`message`、`gained`、`ending`） | 选项不存在返回失败；条件不足返回失败并附带条件说明，状态不变 |
| `StoryEngine.resolveEnding(endingId, target)` | 结局编号、指认对象 | `Ending` | 指认陈砚且三证齐全 → 真相；其余 → 误判；旁证与标记追加段落 |
| `StoryEngine.nextHint()` | 无 | `string` | 已结案返回结案提示；否则按线索 / 标记 / 线索数给出下一步目标 |
| `SaveService.init(context)` | Ability 上下文 | `Promise<void>` | RDB 初始化失败时置空主存储，仅保留 Preferences 兜底；任一通道可用即视为就绪 |
| `SaveService.save(state, slot)` | 状态快照、槽位号 | `Promise<void>` | 槽位非法（0~3 之外）抛错；先写兜底再写 RDB，单通道失败不静默丢进度 |
| `SaveService.load(slot)` | 槽位号 | `Promise<GameState \| null>` | RDB 优先，无记录或解析失败回退兜底；空槽 / 损坏存档返回 `null` |
| `SaveService.listSlots()` | 无 | `Promise<SlotInfo[]>` | 4 个槽位空槽占位；RDB 行优先，缺失项用兜底补齐 |
| `SaveService.remove(slot)` / `clearAll()` | 槽位号 / 无 | `Promise<void>` | RDB 与兜底同步清除；删除后槽位重新变空 |
| `PrefService.getNumber/getBool(key, def)` | 偏好键、缺省值 | 数值 / 布尔 | 服务未就绪或类型不符时回落缺省值 |
| `PrefService.increaseOpenCount()` | 无 | `Promise<number>` | 启动次数自增并回写 Preferences |

---

## 4. 代码实现与贡献

### 4.1 核心代码

- **条件判定（`StoryEngine.meets`）**：依次校验线索数下限、必备线索、任一必备线索、必备标记、排除标记与信任值，是所有锁定选项与剧情解锁的统一入口；页面把未解锁选项渲染为灰色并展示条件说明。
- **选项执行与效果应用（`StoryEngine.choose` / `applyEffects`）**：命中选项后按效果类型分别写线索、改信任、加标记、推阶段；遇到结局效果则转入结局判定流程，更新阶段为结案并记录时间线。
- **结局拼装（`buildTruth` / `buildWrong`）**：以静态结局正文为基础，依据旁证线索、对峙标记追加段落，按证据链与信任值生成评级结论；读档时只还原结局本身，不重新拼接「指认了谁」的段落。
- **存档双写（`SaveService.save` / `load`）**：每个槽位先写 Preferences 兜底再写 RDB；读取 RDB 优先、异常回退兜底，保证杀进程重开后进度不丢。
- **状态镜像刷新（`Index.ets#syncNode`）**：引擎状态变更后，把当前节点标题、说话人、正文、场景同步到组件 `@State` 镜像，触发剧情页按最新内容重渲染。

### 4.2 技术应用

- **ArkTS / ArkUI（Stage 模型）**：单页面 `pages/Index` 内通过路由状态切换首页、剧情、线索板、存档、结局等视图；选项语气、阶段徽章、锁定状态按模型字段渲染。
- **状态管理**：`GameStore` 使用 `@Observed` 装饰，页面用 `@State` 持有状态与镜像字段；数组一律整体替换（`concat` / `slice`）而非原地 `push`，保证 ArkUI 能感知到变更。
- **数据持久化**：RDB 承担存档槽与事件日志，Preferences 承担偏好与兜底存档；两套库隔离，避免偏好设置与存档数据互相干扰。
- **日志与容错**：关键路径通过 `hilog` 记录初始化、写入、读取与兜底回退；存储初始化失败、存档解析失败、非法槽位均有分支处理，不抛出未捕获异常中断流程。
- **可测试性**：引擎与模型不依赖 UI / 系统 API，本地测试可直接 `new GameStore()` + `new StoryEngine(store)` 构造；持久化测试在设备侧通过 `abilityDelegatorRegistry` 获取上下文。

### 4.3 Git 提交记录

| Commit 短哈希 | 提交说明 | 涉及文件 / 功能 |
| --- | --- | --- |
| `9eafaf3` | feat: 迷雾档案 App 首次提交 | 工程骨架、全部业务源码、模块配置与初始测试 |
| `7befaa5` | 初始版 | README 初始版本 |
| `2a9ae5e` | fix: 提升文字与背景对比度 | `pages/Index.ets` |
| `f39ad1d` | fix: 选择后自动进入下一节点 | `pages/Index.ets` |
| `6fba8e6` | 界面跳转逻辑 | `pages/Index.ets` |
| `d81164f` | 界面跳转逻辑：选项列表随节点切换刷新 | `engine/StoryEngine.ets`、`pages/Index.ets` |
| `37b0451` | 指认跳转界面优化 | `pages/Index.ets` |
| `1a71364` | fix: 修复存档写入后槽位显示为空 | `pages/Index.ets`、`storage/SaveService.ets` |
| `3b7f082` | fix: 存档增加 Preferences 兜底双写，避免进度丢失 | `storage/SaveService.ets`、需求说明书、README |
| `79a03a8` | docs: 补充模型与入口模块注释说明，不改动业务逻辑 | `model/GameModels.ets`、`engine/GameStore.ets`、`entryability/EntryAbility.ets` |

> 个人贡献以 GitHub 实际代码变更与 Commit 记录为准。

---

## 5. 模块测试

### 5.1 Mock 测试设计

- **本地引擎测试（`entry/src/test`）**：不依赖设备与系统存储，直接在内存构造 `GameStore` 与 `StoryEngine`；`Fixtures.ets` 封装常用流程（取读卡器线索、进入档案室、拿齐档案线索、走完整真相路线），避免每个用例重复点一遍剧情。
- **设备持久化测试（`entry/src/ohosTest`）**：在真机 / 模拟器上运行，通过测试上下文初始化 `SaveService` 与 `PrefService`，每个用例前清空存档，验证 RDB 读写、覆盖、空槽、非法槽位、日志删除与偏好回落。
- **三类输入覆盖**：正常路径（有效线索 / 合法槽位）、边界（未取证越级、重复覆盖、空槽、缺省键）、异常（损坏 JSON、非法槽位、证据不足指认）。

### 5.2 测试结果

**本地单元测试（引擎，7 条，无需设备）：**

| 用例 | 覆盖点 | 类型 | 结果 |
| --- | --- | --- | --- |
| `engine_01_initial_state` | 初始节点、阶段、线索数、信任值为初始值 | 正常 | 通过 |
| `engine_02_clue_unlocks_archive` | 拿到 C1 才解锁档案室入口，进入后阶段推进到核验 | 正常 | 通过 |
| `engine_03_locked_choice_rejected` | 越级选择被拒绝，返回失败且状态不变 | 边界 | 通过 |
| `engine_04_press_lin_costs_trust` | 施压获得线索、掉信任、写入标记 | 正常（分支） | 通过 |
| `engine_05_truth_ending` | 六线索 + 三证齐全，指认陈砚进入真相结局 | 正常 | 通过 |
| `engine_06_ending_downgraded` | 缺台账指认陈砚，结局降级为误判 | 异常 | 通过 |
| `engine_07_state_round_trip` | 快照序列化还原字段一致；损坏 JSON 回落默认值 | 边界 | 通过 |

实测记录：`Tests run: 7, Failure: 0, Error: 0, Pass: 7`。

**设备持久化测试（5 条，需真机或模拟器）：**

| 用例 | 覆盖点 | 类型 |
| --- | --- | --- |
| `save_01_round_trip` | 写入 1 号槽后原样读回，列表摘要正确 | 正常 |
| `save_02_overwrite_slot` | 同槽覆盖不追加；自动槽与手动槽隔离 | 边界 |
| `save_03_empty_and_invalid_slot` | 空槽返回 null；99 号槽抛错且不产生脏数据 | 异常 |
| `save_04_log_and_remove` | 日志倒序读回；删除槽位后重新变空 | 正常 |
| `save_05_preferences` | 偏好读写一致；未写入键回落默认值 | 正常 + 边界 |

自动化测试合计 12 条，覆盖正常、边界、异常三类。

### 5.3 问题与修复

- **存档槽位显示为空**：存档写入后列表摘要未正确刷新，槽位展示为空；修复存档服务摘要组装与页面列表刷新逻辑，槽位阶段、线索数、摘要可正常展示（对应提交 `1a71364`）。
- **单点存储导致进度丢失风险**：早期仅依赖 RDB，遇到数据库初始化或读写异常时进度可能丢失；改为 RDB 为主、Preferences 兜底双写，读取时 RDB 优先、异常回退兜底（对应提交 `3b7f082`）。
- **选项列表未随节点刷新**：界面跳转后选项仍停留在上一节点；通过引擎状态与页面 `@State` 镜像同步，保证节点切换后选项列表按最新条件重算（对应提交 `d81164f`、`6fba8e6`）。

### 5.4 验收清单

| 序号 | 验收项 | 通过标准 |
| --- | --- | --- |
| 1 | 完整通关 | 从接案到指认可进入真相结局，流程可复现 |
| 2 | 场景与节点 | 3 个场景均可进入；12 个节点均可到达；选项可用或被正确锁定 |
| 3 | 线索作用 | 未拿 C1 无法进档案室；未拿 C4 无法进办公室；无 C3 摊牌选项锁定 |
| 4 | 线索板 | 6 条线索按场景分组，未获得显示地点，已获得可查看详情 |
| 5 | 状态提示与进度 | 顶部提示随进度变化；五阶段文案与百分比正确，进度条随阶段变化 |
| 6 | 两个结局 | 真相（指认陈砚 + 三证齐全）与误判（其他组合）均可复现 |
| 7 | 自动存档与恢复 | 杀进程后重开弹窗恢复，节点 / 线索 / 信任 / 时间线一致 |
| 8 | 手动存档 | 1~3 号槽保存、读取、删除均生效，跨进程有效 |
| 9 | 设置持久化 | 字号与提示开关重启后保持 |
| 10 | 自动化测试 | 本地 7 条全绿，设备 5 条全绿 |

**验收方式：** 按上表逐项操作并现场演示杀进程恢复与两个结局；展示 GitHub 提交记录与 Contributors；运行本地 `test` 与设备 `ohosTest` 展示测试结果。完整验收环境与清单见需求说明书第 9 节。

---

## 6. 运行与总结

### 6.1 运行效果

一条完整用户流程：冷启动进入首页 → 接下委托进入现场 → 依次在 B402、档案室、学生会办公室取证 → 线索板查阅已获得线索与未发现线索的提示 → 证据链齐备后对质并提交指认 → 进入对应结局页查看评级结论。

> 真机运行截图请放在 `docs/screenshots/`，下表为占位：

| 文件 | 画面 | 建议操作 |
| --- | --- | --- |
| `docs/screenshots/01-home.png` | 首页（标题 + 调查简报 + 三个入口） | 冷启动应用 |
| `docs/screenshots/02-story.png` | 剧情页（进度条、状态徽章、锁定选项） | 进入 B402 现场 |
| `docs/screenshots/03-clue.png` | 线索板（6 张卡，含未发现占位） | 拿到 2 条线索后打开线索板 |
| `docs/screenshots/04-save.png` | 存档页（自动存档 + 3 个手动槽） | 剧情页点「存档」 |
| `docs/screenshots/05-ending.png` | 结局页（真相结局 + 评级） | 走完真相路线 |

### 6.2 数据恢复与集成

- **产生与保存**：每次选择后引擎生成 `GameState` 快照，`autoSave()` 写入 0 号自动槽，同时记录最近存档时间与一条时间线事件；手动存档可写入 1~3 号槽。
- **重启恢复**：冷启动时 `aboutToAppear` 初始化存档与偏好服务，读取自动槽；若存在未结案档案（已有线索或已作选择），弹窗询问「继续 / 重新开始」；继续则 `loadState` 还原快照并回到对应节点，重开则清空存档与日志后重置状态。
- **兜底策略**：RDB 不可用时仍可从 Preferences 兜底库恢复；偏好设置（字号、提示开关）独立于存档保存，重启后保持。

### 6.3 总结与后续计划

项目覆盖了状态机、条件判定、数据建模、RDB / Preferences 持久化与单元测试等鸿蒙应用开发要点：业务规则集中在引擎与模型层，界面只做状态镜像与交互反馈，存储层做主备双通道容错。

后续可继续完善的方向：

- 补充真机截图、自动化演示视频与可复现的操作录屏；
- 围绕 ArkUI 状态管理、`@Observed` / `@State` 与数组整体替换规则，核对版本适配边界；
- 跟进 HarmonyOS API 与 SDK 版本更新，以官方文档与 SDK 版本说明为准，补充新能力的适用版本与局限记录。

---

## 7. 开发环境与构建

### 7.1 命令行构建（产物未签名，不需要签名配置）

```powershell
$env:DEVECO_SDK_HOME="F:\xuexi\DevEco Studio\sdk"
cd F:\xuexi\MistyArchive
& "F:\xuexi\DevEco Studio\tools\node\node.exe" `
  "F:\xuexi\DevEco Studio\tools\hvigor\bin\hvigorw.js" `
  --mode module -p product=default -p module=entry@default assembleHap --no-daemon
```

### 7.2 运行步骤

1. 用 DevEco Studio 打开 `MistyArchive` 目录（`File > Open`），等待 Sync 完成。
2. 配置签名：`File > Project Structure > Signing Configs`，勾选 `Automatically generate signature`（需登录华为账号）。
3. 连接真机或启动模拟器（`Device Manager` 里创建 Phone 实例），点击 Run `entry`。
4. 首次启动进入首页；接案后每次选择都会写入自动存档，杀掉进程再打开会弹出「发现未完成的档案」。

### 7.3 测试命令

```powershell
# 本地单元测试（引擎，无需设备）
& "...\node.exe" "...\hvigorw.js" --mode module -p product=default -p module=entry@default test --no-daemon

# 设备测试（持久化，需真机或模拟器）
# 在 DevEco 中右键 entry/src/ohosTest/ets/test/Persistence.test.ets → Run
```

## 8. 目录结构

```
MistyArchive/
├── AppScope/
│   ├── app.json5                          # bundleName: com.example.mistyarchive
│   └── resources/base/element/string.json
├── entry/src/main/ets/
│   ├── model/GameModels.ets              # 数据模型：State / Node / Choice / Require / Effect / Clue / Ending
│   ├── data/StoryData.ets                # 剧情数据：3 场景、12 节点、6 线索、2 结局
│   ├── engine/GameStore.ets               # 运行时状态容器（@Observed）
│   ├── engine/StoryEngine.ets             # 剧情引擎：条件判定、选项执行、结局判定、下一步提示
│   ├── storage/SaveService.ets           # RDB 存档槽（主）+ Preferences 兜底 + 事件日志
│   ├── storage/PrefService.ets           # Preferences 偏好
│   ├── pages/Index.ets                   # 全部界面：首页/剧情/线索板/存档/结局/弹层
│   ├── entryability/EntryAbility.ets     # 入口 Ability：窗口与首页加载
│   └── entrybackupability/EntryBackupAbility.ets  # 备份回调，仅记录日志
├── entry/src/test/                       # 本地单元测试（引擎）
│   ├── Fixtures.ets
│   ├── List.test.ets
│   └── StoryEngine.test.ets
├── entry/src/ohosTest/ets/test/          # 设备测试（持久化）
│   ├── List.test.ets
│   └── Persistence.test.ets
└── docs/
    ├── 软件需求说明书.md
    └── icon.png
```

## 9. 维护备注

- 本仓库近期的微调以**代码注释与文档说明**为主：补充模型、服务、入口 Ability 上的简要说明，便于后续阅读。
- 所有注释 / 文档改动不参与编译逻辑，不改变剧情分支、线索条件、存档读写与两个结局的判定结果；原有运行行为与产物保持不变。
- 若后续调整剧情或数值，请同步更新 `StoryData.ets`、对应单元测试与本说明文档。
