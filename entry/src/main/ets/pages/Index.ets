import { common } from '@kit.AbilityKit';
import { Clue, Ending, GameState, Scene, SlotInfo, stageName } from '../model/GameModels';
import { GameStore } from '../engine/GameStore';
import { ChoiceView, ChooseResult, StoryEngine } from '../engine/StoryEngine';
import { AUTO_SLOT, saveService } from '../storage/SaveService';
import { PrefKey, prefService } from '../storage/PrefService';

/** 全局配色：深夜档案室（墨蓝 + 旧纸黄） */
export class C {
  static readonly bg: string = '#0B1016';
  static readonly panel: string = '#1B2431';
  static readonly panelDeep: string = '#141B26';
  static readonly line: string = '#FFFFFF1C';
  static readonly text: string = '#F6F1E7';
  static readonly body: string = '#D8DEE8';
  static readonly muted: string = '#98A4B4';
  static readonly gold: string = '#E8C07A';
  /** 金底/暖色底上使用的深色文字 */
  static readonly ink: string = '#17130A';
  static readonly blue: string = '#7FB3D5';
  static readonly purple: string = '#C9A0DC';
  static readonly danger: string = '#E06C6C';
  static readonly good: string = '#86C7A0';
}

@Entry
@Component
struct Index {
  @State store: GameStore = new GameStore();
  @State route: string = 'home';
  @State ready: boolean = false;
  @State slots: SlotInfo[] = [
    SlotInfo.emptySlot(0), SlotInfo.emptySlot(1), SlotInfo.emptySlot(2), SlotInfo.emptySlot(3)
  ];
  @State openCount: number = 0;
  @State fontScale: number = 1;
  @State showHint: boolean = true;
  @State showSetting: boolean = false;
  @State showResume: boolean = false;
  @State showRestart: boolean = false;
  @State toastText: string = '';
  @State toastOn: boolean = false;
  @State activeClue: Clue = new Clue('', '', '', '', '', '', false);
  @State activeClueId: string = '';
  @State ending: Ending = new Ending('', '', '', 'good', '', [], '');
  @State routeTick: number = 0;
  /** 剧情版本号：选择/读档/重开后自增，强制剧情页按最新节点重渲染 */
  @State storyTick: number = 0;
  /** 当前节点/场景的镜像：模板直接读取这些基本类型字段，避免经 engine 中转导致依赖链断裂 */
  @State nodeId: string = 'n01_brief';
  @State nodeTitle: string = '';
  @State nodeSpeaker: string = '';
  @State nodeBody: string = '';
  @State sceneId: string = 'lab';

  private engine: StoryEngine = new StoryEngine(new GameStore());
  private pendingResume: GameState | null = null;
  private toastTimer: number = -1;

  async aboutToAppear(): Promise<void> {
    this.engine = new StoryEngine(this.store);
    const context = getContext(this) as common.UIAbilityContext;
    try {
      await saveService.init(context);
      await prefService.init(context);
      this.openCount = await prefService.increaseOpenCount();
      this.fontScale = prefService.getNumber(PrefKey.FONT_SCALE, 1);
      this.showHint = prefService.getBool(PrefKey.SHOW_HINT, true);
      await this.refreshSlots();
      const auto = await saveService.load(AUTO_SLOT);
      if (auto !== null && auto.endingId === '' && (auto.clues.length > 0 || auto.choiceCount > 0)) {
        this.pendingResume = auto;
        this.showResume = true;
      }
    } catch (error) {
      this.showToast('本地存储初始化失败，本局进度不会被保存');
    }
    this.syncNode();
    this.ready = true;
  }

  aboutToDisappear(): void {
    if (this.toastTimer >= 0) {
      clearTimeout(this.toastTimer);
    }
  }

  // ---------------- 业务动作 ----------------

  private async refreshSlots(): Promise<void> {
    if (!saveService.isReady()) {
      return;
    }
    const list = await saveService.listSlots();
    // 整体替换为新数组副本，确保 @State 感知到列表变更
    this.slots = list.map((item: SlotInfo) => item);
  }

  private showToast(text: string): void {
    this.toastText = text;
    this.toastOn = true;
    if (this.toastTimer >= 0) {
      clearTimeout(this.toastTimer);
    }
    this.toastTimer = setTimeout(() => {
      this.toastOn = false;
    }, 2000);
  }

  /** 把引擎当前节点/场景同步到组件 @State 镜像，触发剧情页按最新内容重渲染 */
  private syncNode(): void {
    const node = this.engine.currentNode();
    this.nodeId = node.id;
    this.nodeTitle = node.title;
    this.nodeSpeaker = node.speaker;
    this.nodeBody = node.body;
    this.sceneId = this.engine.currentScene().id;
    this.storyTick = this.storyTick + 1;
  }

  private go(route: string): void {
    // 路由切换同步赋值，避免在 await 之后由动画帧延迟提交，导致页面不跳转
    this.route = route;
    this.routeTick = this.routeTick + 1;
  }

  private async autoSave(): Promise<void> {
    if (!saveService.isReady()) {
      return;
    }
    const state = this.engine.snapshot();
    await saveService.save(state, AUTO_SLOT);
    await prefService.putNumber(PrefKey.LAST_AUTO_SAVE, Date.now());
    const timeline = state.timeline;
    if (timeline.length > 0) {
      await saveService.appendLog(AUTO_SLOT, timeline[timeline.length - 1]);
    }
    await this.refreshSlots();
  }

  private async startNewCase(clearAll: boolean): Promise<void> {
    if (saveService.isReady()) {
      if (clearAll) {
        await saveService.clearAll();
      } else {
        await saveService.remove(AUTO_SLOT);
      }
    }
    this.engine.reset();
    this.syncNode();
    this.showResume = false;
    this.showRestart = false;
    this.go('story');
    await this.autoSave();
    this.showToast('档案已建立：先去 B402 门口看看');
  }

  private async continueCase(): Promise<void> {
    const state = this.pendingResume;
    if (state === null) {
      this.startNewCase(false);
      return;
    }
    this.engine.loadState(state);
    this.syncNode();
    this.showResume = false;
    this.go('story');
  }

  private async onChoose(choiceId: string): Promise<void> {
    const result: ChooseResult = this.engine.choose(choiceId);
    if (!result.ok) {
      // 选项已失效（节点已前进），先把界面校正到引擎当前节点，避免残留旧选项可点
      this.syncNode();
      this.showToast(result.message);
      return;
    }
    if (result.ending !== null) {
      this.ending = result.ending;
      await this.autoSave();
      this.go('ending');
      return;
    }
    if (result.gained.length > 0) {
      this.showToast('获得线索 · ' + result.gained[0].title);
    }
    await this.autoSave();
    // 引擎已切到下一节点，同步镜像字段让剧情页立即按新节点重渲染
    this.syncNode();
  }

  private async saveToSlot(slot: number): Promise<void> {
    if (!saveService.isReady()) {
      this.showToast('存储未就绪');
      return;
    }
    try {
      await saveService.save(this.engine.snapshot(), slot);
      await this.refreshSlots();
      const target = this.slots[slot];
      if (target === undefined || target.empty) {
        this.showToast('存档未写入成功，请重试');
        return;
      }
      this.showToast('已保存到存档 ' + slot);
    } catch (error) {
      this.showToast('存档写入失败，请重试');
    }
  }

  private async loadFromSlot(slot: number): Promise<void> {
    if (!saveService.isReady()) {
      return;
    }
    const state = await saveService.load(slot);
    if (state === null) {
      this.showToast('这个槽位还是空的');
      return;
    }
    this.engine.loadState(state);
    this.syncNode();
    if (state.endingId !== '') {
      this.ending = this.engine.baseEnding(state.endingId);
    }
    await this.autoSave();
    this.go(state.endingId !== '' ? 'ending' : 'story');
    this.showToast('已读取存档 ' + slot);
  }

  private async deleteSlot(slot: number): Promise<void> {
    if (!saveService.isReady()) {
      return;
    }
    try {
      await saveService.remove(slot);
      await this.refreshSlots();
      this.showToast('已删除存档 ' + slot);
    } catch (error) {
      this.showToast('删除存档失败，请重试');
    }
  }

  private async changeFont(scale: number): Promise<void> {
    this.fontScale = scale;
    if (prefService.isReady()) {
      await prefService.putNumber(PrefKey.FONT_SCALE, scale);
    }
  }

  private async toggleHint(on: boolean): Promise<void> {
    this.showHint = on;
    if (prefService.isReady()) {
      await prefService.putBool(PrefKey.SHOW_HINT, on);
    }
  }

  private formatTime(ts: number): string {
    if (ts <= 0) {
      return '——';
    }
    const d = new Date(ts);
    const h = d.getHours() < 10 ? '0' + d.getHours() : '' + d.getHours();
    const m = d.getMinutes() < 10 ? '0' + d.getMinutes() : '' + d.getMinutes();
    return (d.getMonth() + 1) + '月' + d.getDate() + '日 ' + h + ':' + m;
  }

  private toneColor(tone: string): string {
    if (tone === 'verify') {
      return C.gold;
    }
    if (tone === 'danger') {
      return C.danger;
    }
    if (tone === 'calm') {
      return C.blue;
    }
    return '#FFFFFF26';
  }

  private trustColor(): string {
    if (this.store.trust > 0) {
      return C.good;
    }
    if (this.store.trust < 0) {
      return C.danger;
    }
    return C.body;
  }

  private trustText(): string {
    return this.store.trust > 0 ? '+' + this.store.trust : '' + this.store.trust;
  }

  private currentScene(): Scene {
    const scene = this.engine.sceneById(this.sceneId);
    return scene !== null ? scene : this.engine.currentScene();
  }

  private sceneAccent(): string {
    return this.currentScene().accent;
  }

  private currentTitle(): string {
    return this.nodeTitle;
  }

  private currentSpeaker(): string {
    return this.nodeSpeaker;
  }

  private currentBody(): string {
    return this.nodeBody;
  }

  // ---------------- 通用装饰 ----------------

  @Builder fog() {
    Stack() {
      Column()
        .width('100%')
        .height('100%')
        .linearGradient({
          angle: 165,
          colors: [['#0B1016', 0.0], ['#16202C', 0.5], ['#0B1016', 1.0]]
        })
      Circle({ width: 300, height: 300 })
        .fill(C.gold)
        .opacity(0.055)
        .blur(70)
        .position({ x: -120, y: -90 })
      Circle({ width: 260, height: 260 })
        .fill(C.blue)
        .opacity(0.05)
        .blur(70)
        .position({ x: 200, y: 520 })
    }
    .width('100%')
    .height('100%')
  }

  @Builder backBar(title: string, backRoute: string) {
    Row() {
      Text('‹')
        .fontSize(28)
        .fontColor(C.text)
        .width(38)
        .height(38)
        .textAlign(TextAlign.Center)
        .onClick(() => this.go(backRoute))
      Text(title)
        .fontSize(16)
        .fontColor(C.text)
        .fontWeight(FontWeight.Medium)
        .layoutWeight(1)
      Text('线索板')
        .fontSize(12)
        .fontColor(C.gold)
        .padding({ left: 10, right: 10, top: 5, bottom: 5 })
        .borderRadius(8)
        .backgroundColor('#E8C07A1A')
        .onClick(() => this.go('clue'))
    }
    .width('100%')
    .padding({ left: 8, right: 16, top: 8, bottom: 4 })
  }

  @Builder chip(label: string, value: string, color: string) {
    Row() {
      Text(label).fontSize(10).fontColor(C.muted)
      Text(value).fontSize(12).fontColor(color).fontWeight(FontWeight.Medium).margin({ left: 4 })
    }
    .padding({ left: 8, right: 8, top: 4, bottom: 4 })
    .borderRadius(8)
    .backgroundColor('#FFFFFF10')
    .margin({ right: 6 })
  }

  @Builder stageBar() {
    Column() {
      Row() {
        ForEach([0, 1, 2, 3], (i: number) => {
          Row()
            .height(3)
            .layoutWeight(1)
            .borderRadius(2)
            .backgroundColor(this.store.stage > i ? C.gold : '#FFFFFF1A')
            .margin({ right: 4 })
            .animation({ duration: 320, curve: Curve.EaseOut })
        }, (i: number) => 'seg' + i)
      }
      .width('100%')

      Row() {
        Text('阶段 ' + (this.store.stage + 1) + '/5 · ' + stageName(this.store.stage))
          .fontSize(11)
          .fontColor(C.muted)
        Blank()
        Text('进度 ' + Math.round(this.engine.progress() * 100) + '%')
          .fontSize(11)
          .fontColor(C.gold)
      }
      .width('100%')
      .margin({ top: 6 })
    }
    .width('100%')
  }

  @Builder primaryButton(text: string, onTap: () => void) {
    Row() {
      Text(text)
        .fontSize(15)
        .fontColor('C.ink')
        .fontWeight(FontWeight.Medium)
    }
    .width('100%')
    .height(48)
    .justifyContent(FlexAlign.Center)
    .borderRadius(14)
    .linearGradient({ angle: 90, colors: [[C.gold, 0.0], ['#F0D6A4', 1.0]] })
    .onClick(onTap)
  }

  @Builder ghostButton(text: string, onTap: () => void) {
    Row() {
      Text(text).fontSize(14).fontColor(C.body)
    }
    .width('100%')
    .height(44)
    .justifyContent(FlexAlign.Center)
    .borderRadius(12)
    .backgroundColor('#FFFFFF0D')
    .border({ width: 1, color: C.line })
    .onClick(onTap)
  }

  // ---------------- 首页 ----------------

  @Builder homeView() {
    Column() {
      Row() {
        Text('CASE FILE 017')
          .fontSize(10)
          .fontColor(C.gold)
          .letterSpacing(2)
        Blank()
        Text('打开 ' + this.openCount + ' 次')
          .fontSize(10)
          .fontColor(C.muted)
      }
      .width('100%')
      .padding({ left: 24, right: 24, top: 18 })

      Column() {
        Text('迷雾档案')
          .fontSize(40)
          .fontColor(C.text)
          .fontWeight(FontWeight.Bold)
          .letterSpacing(2)
        Text('校园线索推理 · 多结局探索')
          .fontSize(13)
          .fontColor(C.body)
          .margin({ top: 10 })
        Text('三个场景 · 十二个事件节点 · 六条线索 · 两个结局')
          .fontSize(11)
          .fontColor(C.muted)
          .margin({ top: 6 })
      }
      .alignItems(HorizontalAlign.Start)
      .width('100%')
      .padding({ left: 24, right: 24, top: 46 })

      Column() {
        Row() {
          Text('调查简报')
            .fontSize(12)
            .fontColor(C.gold)
          Blank()
          Text(this.slots[0].empty ? '尚无存档' : '有未完成档案')
            .fontSize(10)
            .fontColor(this.slots[0].empty ? C.muted : C.good)
        }
        .width('100%')

        Text('周三 22:10，实验楼 B 座 402 断电十九分钟。灯再亮起时，装着参赛源码的 U 盘不见了，' +
          '公告栏上多了一封匿名举报信。天亮之前，你需要决定相信谁。')
          .fontSize(12)
          .lineHeight(20)
          .fontColor(C.body)
          .margin({ top: 10 })

        if (!this.slots[0].empty) {
          Row() {
            Text(this.slots[0].summary)
              .fontSize(11)
              .fontColor(C.text)
            Blank()
            Text(this.formatTime(this.slots[0].updatedAt))
              .fontSize(10)
              .fontColor(C.muted)
          }
          .width('100%')
          .margin({ top: 12 })
          .padding({ left: 10, right: 10, top: 8, bottom: 8 })
          .borderRadius(10)
          .backgroundColor('#E8C07A14')
        }
      }
      .width('100%')
      .padding(16)
      .borderRadius(16)
      .backgroundColor(C.panel)
      .border({ width: 1, color: C.line })
      .margin({ left: 20, right: 20, top: 30 })

      Column() {
        if (!this.slots[0].empty) {
          this.primaryButton('继续调查 · ' + stageName(this.slots[0].stage), () => {
            this.continueCase();
          })
          Row().height(10)
          this.ghostButton('重开一份档案', () => {
            this.showRestart = true;
          })
        } else {
          this.primaryButton('接受调查', () => {
            this.startNewCase(false);
          })
          Row().height(10)
          this.ghostButton('先看看线索板', () => {
            this.go('clue');
          })
        }
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 22 })

      Row() {
        this.quickEntry('🗂', '线索板', 'clue')
        this.quickEntry('💾', '存档', 'save')
        this.quickEntry('⚙️', '设置', 'setting')
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 14 })

      Blank()

      Text('HarmonyOS 5.0.5 · API 17 · ArkTS / ArkUI')
        .fontSize(10)
        .fontColor('#4C5666')
        .margin({ bottom: 18 })
    }
    .width('100%')
    .height('100%')
    .transition(TransitionEffect.OPACITY.combine(TransitionEffect.translate({ y: 18 })))
  }

  @Builder quickEntry(icon: string, label: string, route: string) {
    Column() {
      Text(icon).fontSize(20)
      Text(label).fontSize(11).fontColor(C.body).margin({ top: 6 })
    }
    .layoutWeight(1)
    .height(72)
    .justifyContent(FlexAlign.Center)
    .borderRadius(14)
    .backgroundColor(C.panelDeep)
    .margin({ right: route === 'setting' ? 0 : 8 })
    .onClick(() => {
      if (route === 'setting') {
        this.showSetting = true;
      } else {
        if (route === 'save') {
          this.refreshSlots();
        }
        this.go(route);
      }
    })
  }

  // ---------------- 剧情页 ----------------

  @Builder storyView() {
    Column() {
      this.backBar(this.currentScene().name, 'home')

      Column() {
        Row() {
          Text(this.currentScene().icon)
            .fontSize(13)
          Text(this.currentScene().place)
            .fontSize(11)
            .fontColor(this.sceneAccent())
            .margin({ left: 6 })
          Blank()
          Text('事件 ' + (this.store.choiceCount + 1))
            .fontSize(10)
            .fontColor(C.muted)
        }
        .width('100%')

        Row() {
          this.chip('线索', this.store.clues.length + '/6', C.gold)
          this.chip('关键', this.engine.chainCount() + '/3', C.gold)
          this.chip('信任', this.trustText(), this.trustColor())
        }
        .width('100%')
        .margin({ top: 10 })

        Column() {
          this.stageBar()
        }
        .margin({ top: 12 })

        if (this.showHint) {
          Row() {
            Text('◈')
              .fontSize(11)
              .fontColor(C.gold)
            Text(this.engine.nextHint())
              .fontSize(11)
              .fontColor('#EAD9B8')
              .layoutWeight(1)
              .margin({ left: 6 })
          }
          .width('100%')
          .padding({ left: 10, right: 10, top: 8, bottom: 8 })
          .borderRadius(10)
          .backgroundColor('#E8C07A12')
          .margin({ top: 10 })
        }
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 4 })

      Scroll() {
        Column() {
          Column() {
            Text(this.storyTick.toString()).width(0).height(0).opacity(0)
            Row() {
              Text(this.currentSpeaker())
                .fontSize(11)
                .fontColor(this.sceneAccent())
                .padding({ left: 8, right: 8, top: 3, bottom: 3 })
                .borderRadius(6)
                .backgroundColor('#FFFFFF12')
              Blank()
              Text(this.currentTitle())
                .fontSize(11)
                .fontColor(C.muted)
            }
            .width('100%')

            Text(this.currentBody())
              .fontSize(15 * this.fontScale)
              .lineHeight(26 * this.fontScale)
              .fontColor(C.text)
              .width('100%')
              .margin({ top: 14 })
          }
          .width('100%')
          .padding(18)
          .borderRadius(18)
          .backgroundColor(C.panel)
          .border({ width: 1, color: C.line })
          .animation({ duration: 280, curve: Curve.EaseOut })
          .id('node-' + this.storyTick)

          Column() {
            Text('你的选择')
              .fontSize(11)
              .fontColor(C.muted)
              .width('100%')
              .margin({ bottom: 10 })

            ForEach(this.engine.choicesOfNode(this.nodeId), (item: ChoiceView, index: number) => {
              this.choiceCard(item, index)
            }, (item: ChoiceView) => this.nodeId + '-' + item.choice.id)
          }
          .width('100%')
          .margin({ top: 16 })
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 14, bottom: 24 })
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .align(Alignment.Top)

      Row() {
        Text('线索板')
          .fontSize(12)
          .fontColor(C.gold)
          .padding({ left: 14, right: 14, top: 9, bottom: 9 })
          .borderRadius(10)
          .backgroundColor('#E8C07A1A')
          .onClick(() => this.go('clue'))
        Blank()
        Text('存档')
          .fontSize(12)
          .fontColor(C.body)
          .padding({ left: 14, right: 14, top: 9, bottom: 9 })
          .borderRadius(10)
          .backgroundColor('#FFFFFF0D')
          .onClick(() => this.go('save'))
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 8, bottom: 14 })
      .backgroundColor('#0B1016CC')
    }
    .width('100%')
    .height('100%')
    .transition(TransitionEffect.OPACITY.combine(TransitionEffect.translate({ x: 24 })))
  }

  @Builder choiceCard(item: ChoiceView, index: number) {
    Column() {
      Row() {
        Text((index + 1).toString())
          .fontSize(11)
          .fontColor(item.unlocked ? C.gold : C.muted)
          .width(20)
          .height(20)
          .textAlign(TextAlign.Center)
          .borderRadius(10)
          .backgroundColor(item.unlocked ? '#2A3342' : '#FFFFFF0A')
        Column() {
          Text(item.choice.label)
            .fontSize(14 * this.fontScale)
            .fontColor(item.unlocked ? C.text : '#6D7686')
            .width('100%')
          if (item.choice.detail.length > 0) {
            Text(item.choice.detail)
              .fontSize(11)
              .fontColor(item.unlocked ? C.muted : '#8A95A5')
              .width('100%')
              .margin({ top: 4 })
          }
        }
        .layoutWeight(1)
        .margin({ left: 10 })

        if (!item.unlocked) {
          Text('锁定')
            .fontSize(10)
            .fontColor('#8A93A3')
            .padding({ left: 6, right: 6, top: 2, bottom: 2 })
            .borderRadius(6)
            .backgroundColor('#FFFFFF0D')
        }
      }
      .width('100%')

      if (!item.unlocked && item.reason.length > 0) {
        Text(item.reason)
          .fontSize(10)
          .fontColor('#7A8494')
          .width('100%')
          .margin({ top: 7, left: 30 })
      }
    }
    .width('100%')
    .padding(13)
    .borderRadius(14)
    .backgroundColor(item.unlocked ? C.panel : C.panelDeep)
    .border({ width: 1, color: item.unlocked ? this.toneColor(item.choice.tone) : '#FFFFFF10' })
    .margin({ bottom: 10 })
    .animation({ duration: 200 })
    .onClick(() => {
      if (item.unlocked) {
        this.onChoose(item.choice.id);
      } else {
        this.showToast(item.reason.length > 0 ? item.reason : '条件不足');
      }
    })
  }

  // ---------------- 线索板 ----------------

  @Builder clueView() {
    Column() {
      Row() {
        Text('‹')
          .fontSize(28)
          .fontColor(C.text)
          .width(38)
          .height(38)
          .textAlign(TextAlign.Center)
          .onClick(() => this.go(this.store.endingId !== '' ? 'ending' : 'story'))
        Text('线索板')
          .fontSize(16)
          .fontColor(C.text)
          .fontWeight(FontWeight.Medium)
          .layoutWeight(1)
        Text(this.store.clues.length + '/6')
          .fontSize(12)
          .fontColor(C.gold)
      }
      .width('100%')
      .padding({ left: 8, right: 18, top: 8 })

      Text('点击已发现的线索查看细节。关键证据会在卡片右上角标注。')
        .fontSize(11)
        .fontColor(C.muted)
        .width('100%')
        .padding({ left: 18, right: 18, top: 6, bottom: 10 })

      Scroll() {
        Column() {
          ForEach(this.engine.allScenes(), (scene: Scene) => {
            Column() {
              Row() {
                Text(scene.icon).fontSize(14)
                Text(scene.name)
                  .fontSize(12)
                  .fontColor(scene.accent)
                  .margin({ left: 6 })
                Blank()
                Text(this.engine.sceneClueProgress(scene.id))
                  .fontSize(10)
                  .fontColor(C.muted)
              }
              .width('100%')
              .margin({ bottom: 8 })

              ForEach(this.engine.allClues(), (clue: Clue) => {
                if (this.engine.clueScene(clue.id) === scene.id) {
                  this.clueCard(clue, this.store.hasClue(clue.id))
                }
              }, (clue: Clue) => clue.id)
            }
            .width('100%')
            .margin({ bottom: 18 })
          }, (scene: Scene) => scene.id)
        }
        .width('100%')
        .padding({ left: 16, right: 16, bottom: 24 })
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .height('100%')
    .transition(TransitionEffect.OPACITY)
  }

  @Builder clueCard(clue: Clue, found: boolean) {
    Column() {
      Row() {
        Text(found ? clue.title : '未发现的线索')
          .fontSize(13)
          .fontColor(found ? C.text : '#6D7686')
          .fontWeight(found ? FontWeight.Medium : FontWeight.Normal)
        Blank()
        if (found && clue.keyEvidence) {
          Text('关键')
            .fontSize(9)
            .fontColor('C.ink')
            .padding({ left: 5, right: 5, top: 2, bottom: 2 })
            .borderRadius(5)
            .backgroundColor(C.gold)
        } else {
          Text(clue.category)
            .fontSize(9)
            .fontColor('#7C8798')
        }
      }
      .width('100%')

      Text(found ? clue.summary : '在 ' + this.cluePlaceName(clue.id) + ' 继续调查')
        .fontSize(11)
        .fontColor(found ? C.body : '#7E8999')
        .width('100%')
        .margin({ top: 6 })
        .maxLines(2)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }
    .width('100%')
    .padding(12)
    .borderRadius(12)
    .backgroundColor(found ? C.panel : C.panelDeep)
    .border({ width: 1, color: found ? '#FFFFFF18' : '#FFFFFF0A' })
    .margin({ bottom: 8 })
    .onClick(() => {
      if (found) {
        this.activeClue = clue;
        this.activeClueId = clue.id;
      } else {
        this.showToast('线索尚未发现：' + this.cluePlaceName(clue.id));
      }
    })
  }

  private cluePlaceName(clueId: string): string {
    const sceneId = this.engine.clueScene(clueId);
    if (sceneId === 'lab') {
      return '实验楼 B402';
    }
    if (sceneId === 'archive') {
      return '图书馆档案室';
    }
    return '学生会办公室';
  }

  @Builder clueDetail() {
    Column() {
      Column() {
        Row() {
          Text(this.activeClue.category)
            .fontSize(10)
            .fontColor(C.gold)
          Blank()
          Text('关闭')
            .fontSize(11)
            .fontColor(C.muted)
            .onClick(() => {
              this.activeClueId = '';
            })
        }
        .width('100%')

        Text(this.activeClue.title)
          .fontSize(20)
          .fontColor(C.text)
          .fontWeight(FontWeight.Bold)
          .width('100%')
          .margin({ top: 12 })

        Text(this.activeClue.place)
          .fontSize(11)
          .fontColor(C.muted)
          .width('100%')
          .margin({ top: 6 })

        Divider().color(C.line).margin({ top: 14, bottom: 14 })

        Text(this.activeClue.detail)
          .fontSize(14 * this.fontScale)
          .lineHeight(24 * this.fontScale)
          .fontColor(C.body)
          .width('100%')

        if (this.activeClue.keyEvidence) {
          Row() {
            Text('◈ 关键证据：可用于指认陈砚的证据链')
              .fontSize(11)
              .fontColor('#EAD9B8')
          }
          .width('100%')
          .padding(10)
          .borderRadius(10)
          .backgroundColor('#E8C07A14')
          .margin({ top: 16 })
        }
      }
      .width('100%')
      .padding(22)
      .borderRadius(20)
      .backgroundColor('#161E28')
      .border({ width: 1, color: '#FFFFFF1F' })
    }
    .width('86%')
    .padding(20)
    .justifyContent(FlexAlign.Center)
    .onClick(() => {
      this.activeClueId = '';
    })
  }

  // ---------------- 存档页 ----------------

  @Builder saveView() {
    Column() {
      Row() {
        Text('‹')
          .fontSize(28)
          .fontColor(C.text)
          .width(38)
          .height(38)
          .textAlign(TextAlign.Center)
          .onClick(() => this.go(this.store.endingId !== '' ? 'ending' : 'story'))
        Text('存档与进度')
          .fontSize(16)
          .fontColor(C.text)
          .fontWeight(FontWeight.Medium)
          .layoutWeight(1)
      }
      .width('100%')
      .padding({ left: 8, right: 18, top: 8 })

      Text('每次选择都会写入自动存档。关闭应用后重新打开，可从自动存档继续。')
        .fontSize(11)
        .fontColor(C.muted)
        .width('100%')
        .padding({ left: 18, right: 18, top: 6, bottom: 12 })

      Scroll() {
        Column() {
          ForEach(this.slots, (info: SlotInfo) => {
            this.slotCard(info)
          }, (info: SlotInfo) => 'slot' + info.slot + '_' + info.updatedAt + (info.empty ? '_e' : '_f'))

          Column() {
            Text('危险操作')
              .fontSize(11)
              .fontColor(C.danger)
              .width('100%')
            Text('重开会清空自动存档并从头开始；清空全部会连手动存档一起删除。')
              .fontSize(10)
              .fontColor(C.muted)
              .width('100%')
              .margin({ top: 6 })
            Row() {
              Text('重开本案')
                .fontSize(12)
                .fontColor(C.text)
                .padding({ left: 12, right: 12, top: 8, bottom: 8 })
                .borderRadius(9)
                .backgroundColor('#FFFFFF0D')
                .onClick(() => {
                  this.showRestart = true;
                })
              Text('清空全部存档')
                .fontSize(12)
                .fontColor(C.danger)
                .padding({ left: 12, right: 12, top: 8, bottom: 8 })
                .borderRadius(9)
                .backgroundColor('#E06C6C14')
                .margin({ left: 10 })
                .onClick(async () => {
                  await saveService.clearAll();
                  await this.refreshSlots();
                  this.showToast('全部存档已清空');
                })
            }
            .width('100%')
            .margin({ top: 10 })
          }
          .width('100%')
          .padding(14)
          .borderRadius(14)
          .backgroundColor(C.panelDeep)
          .border({ width: 1, color: '#E06C6C26' })
        }
        .width('100%')
        .padding({ left: 16, right: 16, bottom: 24 })
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .height('100%')
    .transition(TransitionEffect.OPACITY)
  }

  @Builder slotCard(info: SlotInfo) {
    Column() {
      Row() {
        Text(info.slot === 0 ? '自动存档' : '存档 ' + info.slot)
          .fontSize(13)
          .fontColor(info.slot === 0 ? C.gold : C.text)
          .fontWeight(FontWeight.Medium)
        Blank()
        Text(info.empty ? '空' : this.formatTime(info.updatedAt))
          .fontSize(10)
          .fontColor(C.muted)
      }
      .width('100%')

      if (info.empty) {
        Text('还没有写入进度')
          .fontSize(11)
          .fontColor('#828D9D')
          .width('100%')
          .margin({ top: 8 })
      } else {
        Row() {
          Text(info.summary)
            .fontSize(11)
            .fontColor(C.body)
          Blank()
          Text('信任 ' + (info.trust > 0 ? '+' + info.trust : '' + info.trust))
            .fontSize(10)
            .fontColor(C.muted)
        }
        .width('100%')
        .margin({ top: 8 })
      }

      Row() {
        if (info.slot !== 0) {
          Text('保存当前')
            .fontSize(11)
            .fontColor(C.gold)
            .padding({ left: 10, right: 10, top: 6, bottom: 6 })
            .borderRadius(8)
            .backgroundColor('#E8C07A1A')
            .onClick(() => this.saveToSlot(info.slot))
        }
        if (!info.empty) {
          Text('读取')
            .fontSize(11)
            .fontColor(C.text)
            .padding({ left: 10, right: 10, top: 6, bottom: 6 })
            .borderRadius(8)
            .backgroundColor('#FFFFFF12')
            .margin({ left: info.slot === 0 ? 0 : 8 })
            .onClick(() => this.loadFromSlot(info.slot))
          if (info.slot !== 0) {
            Text('删除')
              .fontSize(11)
              .fontColor(C.danger)
              .padding({ left: 10, right: 10, top: 6, bottom: 6 })
              .borderRadius(8)
              .backgroundColor('#E06C6C14')
              .margin({ left: 8 })
              .onClick(() => this.deleteSlot(info.slot))
          }
        }
        Blank()
        if (info.endingId !== '') {
          Text('已结案')
            .fontSize(10)
            .fontColor(C.good)
        }
      }
      .width('100%')
      .margin({ top: 10 })
    }
    .width('100%')
    .padding(14)
    .borderRadius(14)
    .backgroundColor(C.panel)
    .border({ width: 1, color: C.line })
    .margin({ bottom: 10 })
  }

  // ---------------- 结局页 ----------------

  @Builder endingView() {
    Scroll() {
      Column() {
        Row() {
          Text('‹')
            .fontSize(28)
            .fontColor(C.text)
            .width(38)
            .height(38)
            .textAlign(TextAlign.Center)
            .onClick(() => this.go('home'))
          Blank()
          Text('结案报告')
            .fontSize(12)
            .fontColor(C.muted)
        }
        .width('100%')
        .padding({ left: 8, right: 20, top: 8 })

        Column() {
          Text(this.ending.badge)
            .fontSize(10)
            .fontColor(this.ending.tone === 'good' ? C.good : C.danger)
            .padding({ left: 8, right: 8, top: 3, bottom: 3 })
            .borderRadius(6)
            .backgroundColor(this.ending.tone === 'good' ? '#86C7A020' : '#E06C6C20')

          Text(this.ending.title)
            .fontSize(30)
            .fontColor(C.text)
            .fontWeight(FontWeight.Bold)
            .width('100%')
            .margin({ top: 14 })

          Text(this.ending.subtitle)
            .fontSize(12)
            .fontColor(C.body)
            .lineHeight(20)
            .width('100%')
            .margin({ top: 10 })

          Divider().color(C.line).margin({ top: 18, bottom: 18 })

          ForEach(this.ending.paragraphs, (para: string, index: number) => {
            Text(para)
              .fontSize(14 * this.fontScale)
              .lineHeight(25 * this.fontScale)
              .fontColor(C.body)
              .width('100%')
              .margin({ bottom: 14 })
          }, (para: string, index: number) => 'p' + index)

          Row() {
            Text('◈ ' + this.ending.verdict)
              .fontSize(11)
              .fontColor(this.ending.tone === 'good' ? '#EAD9B8' : '#E4A0A0')
          }
          .width('100%')
          .padding(12)
          .borderRadius(10)
          .backgroundColor(this.ending.tone === 'good' ? '#E8C07A14' : '#E06C6C14')

          Row() {
            this.chip('线索', this.store.clues.length + '/6', C.gold)
            this.chip('轮次', this.store.choiceCount + '', C.body)
            this.chip('信任', this.trustText(), this.trustColor())
          }
          .width('100%')
          .margin({ top: 14 })
        }
        .width('100%')
        .padding(20)
        .borderRadius(18)
        .backgroundColor(C.panel)
        .border({ width: 1, color: this.ending.tone === 'good' ? '#E8C07A33' : '#E06C6C33' })
        .margin({ top: 16 })
        .animation({ duration: 420, curve: Curve.EaseOut })

        Column() {
          this.primaryButton('再查一次', () => {
            this.showRestart = true;
          })
          Row().height(10)
          this.ghostButton('回到首页', () => {
            this.go('home');
          })
        }
        .width('100%')
        .margin({ top: 18 })

        Text('线索与选择已写入自动存档，可随时回到线索板复查。')
          .fontSize(10)
          .fontColor('#4C5666')
          .margin({ top: 16, bottom: 24 })
      }
      .width('100%')
      .padding({ left: 16, right: 16 })
    }
    .width('100%')
    .height('100%')
    .scrollBar(BarState.Off)
    .transition(TransitionEffect.OPACITY.combine(TransitionEffect.scale({ x: 0.98, y: 0.98 })))
  }

  // ---------------- 弹层 ----------------

  @Builder settingLayer() {
    Column() {
      Column() {
        Row() {
          Text('阅读设置')
            .fontSize(16)
            .fontColor(C.text)
            .fontWeight(FontWeight.Medium)
          Blank()
          Text('关闭')
            .fontSize(11)
            .fontColor(C.muted)
            .onClick(() => {
              this.showSetting = false;
            })
        }
        .width('100%')

        Text('正文字号')
          .fontSize(11)
          .fontColor(C.muted)
          .width('100%')
          .margin({ top: 18 })

        Row() {
          this.settingOption('小', 0.9)
          this.settingOption('标准', 1)
          this.settingOption('大', 1.15)
        }
        .width('100%')
        .margin({ top: 8 })

        Row() {
          Column() {
            Text('关键状态提示')
              .fontSize(13)
              .fontColor(C.text)
            Text('在剧情页顶部显示下一步目标')
              .fontSize(10)
              .fontColor(C.muted)
              .margin({ top: 4 })
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)
          Toggle({ type: ToggleType.Switch, isOn: this.showHint })
            .selectedColor(C.gold)
            .onChange((isOn: boolean) => {
              this.toggleHint(isOn);
            })
        }
        .width('100%')
        .margin({ top: 22 })

        Text('设置会写入 Preferences，下次打开仍然有效。')
          .fontSize(10)
          .fontColor('#828D9D')
          .width('100%')
          .margin({ top: 18 })
      }
      .width('86%')
      .padding(22)
      .borderRadius(20)
      .backgroundColor('#161E28')
      .border({ width: 1, color: '#FFFFFF1F' })
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .backgroundColor('#00000088')
    .onClick(() => {
      this.showSetting = false;
    })
  }

  @Builder settingOption(label: string, scale: number) {
    Text(label)
      .fontSize(12)
      .fontColor(this.fontScale === scale ? 'C.ink' : C.body)
      .layoutWeight(1)
      .height(38)
      .textAlign(TextAlign.Center)
      .borderRadius(9)
      .backgroundColor(this.fontScale === scale ? C.gold : '#FFFFFF0D')
      .margin({ right: 8 })
      .onClick(() => this.changeFont(scale))
  }

  @Builder resumeLayer() {
    Column() {
      Column() {
        Text('发现未完成的档案')
          .fontSize(17)
          .fontColor(C.text)
          .fontWeight(FontWeight.Medium)
        Text('上次调查停留在「' + stageName(this.store.stage) + '」阶段。要从断点继续吗？')
          .fontSize(12)
          .fontColor(C.body)
          .lineHeight(20)
          .margin({ top: 10 })
        if (this.pendingResume !== null) {
          Text('进度：' + this.pendingResume.clues.length + ' 条线索 · ' +
            this.pendingResume.choiceCount + ' 次选择')
            .fontSize(11)
            .fontColor(C.muted)
            .margin({ top: 8 })
        }
        Row() {
          Text('继续调查')
            .fontSize(14)
            .fontColor('C.ink')
            .layoutWeight(1)
            .height(44)
            .textAlign(TextAlign.Center)
            .borderRadius(12)
            .backgroundColor(C.gold)
            .onClick(() => this.continueCase())
          Text('重新开始')
            .fontSize(14)
            .fontColor(C.body)
            .layoutWeight(1)
            .height(44)
            .textAlign(TextAlign.Center)
            .borderRadius(12)
            .backgroundColor('#FFFFFF0D')
            .margin({ left: 10 })
            .onClick(() => this.startNewCase(false))
        }
        .width('100%')
        .margin({ top: 20 })
      }
      .width('88%')
      .padding(22)
      .borderRadius(20)
      .backgroundColor('#161E28')
      .border({ width: 1, color: '#FFFFFF1F' })
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .backgroundColor('#00000099')
  }

  @Builder restartLayer() {
    Column() {
      Column() {
        Text('重开一份档案？')
          .fontSize(17)
          .fontColor(C.text)
          .fontWeight(FontWeight.Medium)
        Text('自动存档会被清空，当前进度不可恢复。手动存档 1~3 会保留。')
          .fontSize(12)
          .fontColor(C.body)
          .lineHeight(20)
          .margin({ top: 10 })
        Row() {
          Text('确认重开')
            .fontSize(14)
            .fontColor('C.ink')
            .layoutWeight(1)
            .height(44)
            .textAlign(TextAlign.Center)
            .borderRadius(12)
            .backgroundColor(C.gold)
            .onClick(() => this.startNewCase(false))
          Text('取消')
            .fontSize(14)
            .fontColor(C.body)
            .layoutWeight(1)
            .height(44)
            .textAlign(TextAlign.Center)
            .borderRadius(12)
            .backgroundColor('#FFFFFF0D')
            .margin({ left: 10 })
            .onClick(() => {
              this.showRestart = false;
            })
        }
        .width('100%')
        .margin({ top: 20 })
      }
      .width('88%')
      .padding(22)
      .borderRadius(20)
      .backgroundColor('#161E28')
      .border({ width: 1, color: '#FFFFFF1F' })
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .backgroundColor('#00000099')
  }

  @Builder toastLayer() {
    Row() {
      Text(this.toastText)
        .fontSize(12)
        .fontColor('C.ink')
        .lineHeight(18)
    }
    .padding({ left: 16, right: 16, top: 10, bottom: 10 })
    .borderRadius(12)
    .backgroundColor('#E8C07AF2')
    .margin({ bottom: 90 })
    .opacity(this.toastOn ? 1 : 0)
    .translate({ y: this.toastOn ? 0 : 12 })
    .animation({ duration: 240, curve: Curve.EaseOut })
  }

  // ---------------- 根 ----------------

  build() {
    Stack({ alignContent: Alignment.Center }) {
      this.fog()

      if (!this.ready) {
        Column() {
          LoadingProgress().width(36).height(36).color(C.gold)
          Text('正在打开档案…').fontSize(12).fontColor(C.muted).margin({ top: 12 })
        }
      } else {
        Stack() {
          if (this.route === 'home') {
            this.homeView()
          } else if (this.route === 'story') {
            this.storyView()
          } else if (this.route === 'clue') {
            this.clueView()
          } else if (this.route === 'save') {
            this.saveView()
          } else if (this.route === 'ending') {
            this.endingView()
          }
        }
        .width('100%')
        .height('100%')

        if (this.activeClueId.length > 0) {
          this.clueDetail()
        }
        if (this.showSetting) {
          this.settingLayer()
        }
        if (this.showResume) {
          this.resumeLayer()
        }
        if (this.showRestart) {
          this.restartLayer()
        }
        if (this.toastOn) {
          this.toastLayer()
        }
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(C.bg)
    .clip(true)
  }
}