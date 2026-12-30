import {
  Choice, Clue, ClueId, Effect, Ending, EndingId, EventNode, Flag, GameStage, GameState, Require, Scene, stageName
} from '../model/GameModels';
import { buildClues, buildEndings, buildNodes, buildScenes } from '../data/StoryData';
import { GameStore } from './GameStore';

/** 带可用性判断的选项视图，供界面直接渲染（锁定的显示为灰色 + 条件说明） */
export class ChoiceView {
  choice: Choice;
  unlocked: boolean;
  reason: string;

  constructor(choice: Choice, unlocked: boolean, reason: string) {
    this.choice = choice;
    this.unlocked = unlocked;
    this.reason = reason;
  }
}

/** 一次选择的结果 */
export class ChooseResult {
  ok: boolean;
  message: string;
  gained: Clue[];
  ending: Ending | null;

  constructor(ok: boolean, message: string, gained: Clue[], ending: Ending | null) {
    this.ok = ok;
    this.message = message;
    this.gained = gained;
    this.ending = ending;
  }

  static fail(message: string): ChooseResult {
    return new ChooseResult(false, message, [], null);
  }

  static success(gained: Clue[], ending: Ending | null): ChooseResult {
    return new ChooseResult(true, '', gained, ending);
  }
}

/**
 * 剧情引擎：解释 StoryData 里的节点、条件与效果，维护状态并判定结局。
 * 不依赖任何 UI 或系统 API，因此可以在本地单元测试里直接构造。
 */
export class StoryEngine {
  private nodes: Map<string, EventNode> = new Map<string, EventNode>();
  private clues: Map<string, Clue> = new Map<string, Clue>();
  private scenes: Map<string, Scene> = new Map<string, Scene>();
  private endings: Map<string, Ending> = new Map<string, Ending>();
  store: GameStore;

  constructor(store: GameStore) {
    this.store = store;
    this.indexData();
  }

  private indexData(): void {
    const sceneList: Scene[] = buildScenes();
    for (let i = 0; i < sceneList.length; i++) {
      this.scenes.set(sceneList[i].id, sceneList[i]);
    }
    const clueList: Clue[] = buildClues();
    for (let i = 0; i < clueList.length; i++) {
      this.clues.set(clueList[i].id, clueList[i]);
    }
    const nodeList: EventNode[] = buildNodes();
    for (let i = 0; i < nodeList.length; i++) {
      this.nodes.set(nodeList[i].id, nodeList[i]);
    }
    const endingList: Ending[] = buildEndings();
    for (let i = 0; i < endingList.length; i++) {
      this.endings.set(endingList[i].id, endingList[i]);
    }
  }

  // ---------------- 查询 ----------------

  nodeById(nodeId: string): EventNode | null {
    const node = this.nodes.get(nodeId);
    return node === undefined ? null : node;
  }

  currentNode(): EventNode {
    const node = this.nodeById(this.store.nodeId);
    if (node !== null) {
      return node;
    }
    const fallback = this.nodeById('n01_brief');
    if (fallback !== null) {
      return fallback;
    }
    return new EventNode('n00', 'lab', '空档案', '系统', '剧情数据缺失。', Require.none(), [], [], -1);
  }

  currentScene(): Scene {
    const scene = this.scenes.get(this.store.sceneId);
    if (scene !== undefined) {
      return scene;
    }
    const list: Scene[] = buildScenes();
    return list[0];
  }

  sceneById(sceneId: string): Scene | null {
    const scene = this.scenes.get(sceneId);
    return scene === undefined ? null : scene;
  }

  allScenes(): Scene[] {
    const result: Scene[] = [];
    this.scenes.forEach((value: Scene) => {
      result.push(value);
    });
    return result;
  }

  allClues(): Clue[] {
    const result: Clue[] = [];
    for (let i = 0; i < ClueId.ALL.length; i++) {
      const clue = this.clues.get(ClueId.ALL[i]);
      if (clue !== undefined) {
        result.push(clue);
      }
    }
    return result;
  }

  clueById(clueId: string): Clue | null {
    const clue = this.clues.get(clueId);
    return clue === undefined ? null : clue;
  }

  foundClues(): Clue[] {
    const result: Clue[] = [];
    const list = this.allClues();
    for (let i = 0; i < list.length; i++) {
      if (this.store.hasClue(list[i].id)) {
        result.push(list[i]);
      }
    }
    return result;
  }

  sceneClueProgress(sceneId: string): string {
    const list = this.allClues();
    let total = 0;
    let found = 0;
    for (let i = 0; i < list.length; i++) {
      if (this.clueScene(list[i].id) === sceneId) {
        total = total + 1;
        if (this.store.hasClue(list[i].id)) {
          found = found + 1;
        }
      }
    }
    return found + '/' + total;
  }

  /** 线索归属场景（用于线索板分组） */
  clueScene(clueId: string): string {
    if (clueId === ClueId.READER || clueId === ClueId.PAPER || clueId === ClueId.CONTRADICTION) {
      return 'lab';
    }
    if (clueId === ClueId.LEDGER || clueId === ClueId.CCTV || clueId === ClueId.SU_BACKUP) {
      return 'archive';
    }
    return 'office';
  }

  hasClue(clueId: string): boolean {
    return this.store.hasClue(clueId);
  }

  hasFlag(flag: string): boolean {
    return this.store.hasFlag(flag);
  }

  // ---------------- 条件 ----------------

  /**
   * 判定当前状态是否满足选项 / 节点的解锁条件。
   * 依次校验线索数下限、必备线索、任一必备线索、必备标记、排除标记与信任值下限；
   * 任一项不满足即返回 false，且不修改任何运行时状态。
   */
  meets(req: Require): boolean {
    if (req.cluesMin > 0 && this.store.clues.length < req.cluesMin) {
      return false;
    }
    for (let i = 0; i < req.cluesAll.length; i++) {
      if (!this.store.hasClue(req.cluesAll[i])) {
        return false;
      }
    }
    if (req.cluesAny.length > 0) {
      let any = false;
      for (let i = 0; i < req.cluesAny.length; i++) {
        if (this.store.hasClue(req.cluesAny[i])) {
          any = true;
        }
      }
      if (!any) {
        return false;
      }
    }
    for (let i = 0; i < req.flagsAll.length; i++) {
      if (!this.store.hasFlag(req.flagsAll[i])) {
        return false;
      }
    }
    for (let i = 0; i < req.flagsNone.length; i++) {
      if (this.store.hasFlag(req.flagsNone[i])) {
        return false;
      }
    }
    if (this.store.trust < req.trustMin) {
      return false;
    }
    return true;
  }

  /** 把条件翻译成给玩家看的提示语 */
  describeRequire(req: Require): string {
    const parts: string[] = [];
    for (let i = 0; i < req.cluesAll.length; i++) {
      const clue = this.clueById(req.cluesAll[i]);
      if (clue !== null) {
        parts.push(clue.title);
      }
    }
    if (req.cluesMin > 0) {
      parts.push('线索 ≥ ' + req.cluesMin + ' 条');
    }
    for (let i = 0; i < req.flagsAll.length; i++) {
      parts.push(this.flagText(req.flagsAll[i]));
    }
    for (let i = 0; i < req.flagsNone.length; i++) {
      parts.push('未' + this.flagText(req.flagsNone[i]));
    }
    if (req.trustMin > -99) {
      parts.push('信任 ≥ ' + req.trustMin);
    }
    return parts.length === 0 ? '' : '需要：' + parts.join(' · ');
  }

  private flagText(flag: string): string {
    if (flag === Flag.LEDGER_DONE) {
      return '已调阅台账';
    }
    if (flag === Flag.CCTV_DONE) {
      return '已查监控登记';
    }
    if (flag === Flag.SU_DONE) {
      return '已与苏晓谈过';
    }
    if (flag === Flag.READER_DONE) {
      return '已检查读卡器';
    }
    if (flag === Flag.DESK_DONE) {
      return '已翻看工位';
    }
    if (flag === Flag.LIN_DONE) {
      return '已与林澈谈过';
    }
    return '前置条件';
  }

  /** 当前节点的全部选项，含锁定状态 */
  visibleChoices(): ChoiceView[] {
    return this.choicesOfNode(this.store.nodeId);
  }

  /** 指定节点的全部选项，含锁定状态（页面按镜像节点计算，避免中转取到旧节点） */
  choicesOfNode(nodeId: string): ChoiceView[] {
    const node = this.nodeById(nodeId);
    if (node === null) {
      return [];
    }
    const result: ChoiceView[] = [];
    for (let i = 0; i < node.choices.length; i++) {
      const choice = node.choices[i];
      const unlocked = this.meets(choice.require);
      result.push(new ChoiceView(choice, unlocked, this.describeRequire(choice.require)));
    }
    return result;
  }

  // ---------------- 状态变更 ----------------

  reset(): void {
    this.store.reset();
    this.store.addTimeline('接受调查 · 实验楼 B402');
  }

  loadState(state: GameState): void {
    this.store.applyState(state);
  }

  snapshot(): GameState {
    return this.store.snapshot();
  }

  private applyEffects(effects: Effect[]): Clue[] {
    const gained: Clue[] = [];
    for (let i = 0; i < effects.length; i++) {
      const effect = effects[i];
      if (effect.kind === 'clue') {
        if (this.store.addClue(effect.key)) {
          const clue = this.clueById(effect.key);
          if (clue !== null) {
            gained.push(clue);
            this.store.addTimeline('获得线索 · ' + clue.title);
          }
        }
      } else if (effect.kind === 'trust') {
        this.store.trust = this.store.trust + effect.value;
      } else if (effect.kind === 'flag') {
        this.store.addFlag(effect.key);
      } else if (effect.kind === 'stage') {
        if (effect.value > this.store.stage) {
          this.store.stage = effect.value;
        }
      }
    }
    return gained;
  }

  private enterNode(nodeId: string): Clue[] {
    const node = this.nodeById(nodeId);
    if (node === null) {
      return [];
    }
    if (!this.meets(node.require)) {
      return [];
    }
    this.store.nodeId = node.id;
    this.store.sceneId = node.sceneId;
    const gained = this.applyEffects(node.onEnter);
    if (node.stageAfter >= 0 && node.stageAfter > this.store.stage) {
      this.store.stage = node.stageAfter;
    }
    this.store.addTimeline(node.title);
    return gained;
  }

  /** 执行一次选择 */
  choose(choiceId: string): ChooseResult {
    const node = this.currentNode();
    let picked: Choice | null = null;
    for (let i = 0; i < node.choices.length; i++) {
      if (node.choices[i].id === choiceId) {
        picked = node.choices[i];
      }
    }
    if (picked === null) {
      return ChooseResult.fail('选项不存在');
    }
    if (!this.meets(picked.require)) {
      return ChooseResult.fail('条件不足：' + this.describeRequire(picked.require));
    }
    this.store.choiceCount = this.store.choiceCount + 1;
    const gained: Clue[] = this.applyEffects(picked.effects);

    // 是否是最终指认
    let endingId = '';
    for (let i = 0; i < picked.effects.length; i++) {
      if (picked.effects[i].kind === 'ending') {
        endingId = picked.effects[i].key;
      }
    }
    if (endingId !== '') {
      const target = this.verdictTarget(picked.id);
      const ending = this.resolveEnding(endingId, target);
      this.store.endingId = ending.id;
      this.store.stage = GameStage.DONE;
      this.store.addTimeline('结案 · ' + ending.title);
      this.store.updatedAt = Date.now();
      return ChooseResult.success(gained, ending);
    }

    if (picked.nextId !== '') {
      const moved = this.enterNode(picked.nextId);
      for (let i = 0; i < moved.length; i++) {
        gained.push(moved[i]);
      }
    }
    this.store.updatedAt = Date.now();
    return ChooseResult.success(gained, null);
  }

  private verdictTarget(choiceId: string): string {
    if (choiceId === 'ch_verdict_chen') {
      return 'chen';
    }
    if (choiceId === 'ch_verdict_lin') {
      return 'lin';
    }
    if (choiceId === 'ch_verdict_su') {
      return 'su';
    }
    return '';
  }

  /** 关键三证：门禁碎片 + 台账 + 监控登记 */
  hasFullChain(): boolean {
    return this.store.hasClue(ClueId.READER)
      && this.store.hasClue(ClueId.LEDGER)
      && this.store.hasClue(ClueId.CCTV);
  }

  chainCount(): number {
    let count = 0;
    if (this.store.hasClue(ClueId.READER)) {
      count = count + 1;
    }
    if (this.store.hasClue(ClueId.LEDGER)) {
      count = count + 1;
    }
    if (this.store.hasClue(ClueId.CCTV)) {
      count = count + 1;
    }
    return count;
  }

  chainText(): string {
    return '关键证据 ' + this.chainCount() + '/3';
  }

  // ---------------- 结局 ----------------

  resolveEnding(endingId: string, target: string): Ending {
    if (endingId === EndingId.TRUTH) {
      if (target === 'chen' && this.hasFullChain()) {
        return this.buildTruth();
      }
      return this.buildWrong(target === '' ? 'chen' : target);
    }
    return this.buildWrong(target);
  }

  /** 读档时只还原结局本身，不重新拼接"指认了谁"的段落 */
  baseEnding(endingId: string): Ending {
    const ending = this.endings.get(endingId);
    if (ending !== undefined) {
      return ending;
    }
    const fallback = this.endings.get(EndingId.WRONG);
    if (fallback !== undefined) {
      return fallback;
    }
    return new Ending(EndingId.WRONG, '无人认领的举报信', '误判结局', 'bad', '', [], '');
  }

  private buildTruth(): Ending {
    const base = this.endings.get(EndingId.TRUTH);
    const paragraphs: string[] = [];
    if (base !== undefined) {
      for (let i = 0; i < base.paragraphs.length; i++) {
        paragraphs.push(base.paragraphs[i]);
      }
    }
    if (this.store.hasClue(ClueId.SU_BACKUP)) {
      paragraphs.push('苏晓在中午前交出了备用 U 盘。三个月前的备份还在，你们重新编译了全部代码，' +
        '赶在十二点零七分把作品送进了提交入口。她说："下次别一个人扛。"');
    }
    if (this.store.hasClue(ClueId.CONTRADICTION)) {
      paragraphs.push('林澈在报告末尾签了字，也承认了自己 22:06 回楼拿充电器的事。' +
        '他说那是这学期最后悔的一次撒谎——差一点就把自己也写进了嫌疑名单。');
    }
    if (this.store.hasFlag(Flag.CHEN_SHAKEN)) {
      paragraphs.push('第三次询问时，陈砚放弃了辩解，从抽屉最里层摸出那张注销卡，' +
        '放在桌上，说："我只是想让我表弟有个机会。"');
    }
    let verdict = '证据链完整（3/3）';
    if (this.store.hasClue(ClueId.SU_BACKUP) || this.store.hasClue(ClueId.CONTRADICTION)) {
      verdict = '证据链完整（3/3 + 旁证）';
    }
    verdict = verdict + (this.store.trust >= 1 ? ' · 结案评级 A' : ' · 结案评级 B');
    return new Ending(EndingId.TRUTH, base === undefined ? '清晨的第一份报告' : base.title,
      '真相结局', 'good', base === undefined ? '' : base.subtitle, paragraphs, verdict);
  }

  private buildWrong(target: string): Ending {
    const base = this.endings.get(EndingId.WRONG);
    const paragraphs: string[] = [];
    if (base !== undefined) {
      for (let i = 0; i < base.paragraphs.length; i++) {
        paragraphs.push(base.paragraphs[i]);
      }
    }
    let opening = '';
    if (target === 'lin') {
      opening = '你指认了林澈。他没有再解释，只把实验室钥匙放在桌上，' +
        '临走时说："我撒谎是怕被当成贼，不是因为我偷了东西。"';
    } else if (target === 'su') {
      opening = '你指认了苏晓。她摘下耳机，看了你三秒，说了一句"随便吧"，' +
        '然后把那本《嵌入式系统设计》合上，再没抬过头。';
    } else {
      opening = '你指认了陈砚，但手里只有半条证据链。他把你摊开的纸一张张推回来，' +
        '反问："就这些？"';
    }
    const merged: string[] = [opening];
    for (let i = 0; i < paragraphs.length; i++) {
      merged.push(paragraphs[i]);
    }
    return new Ending(EndingId.WRONG, base === undefined ? '无人认领的举报信' : base.title,
      '误判结局', 'bad', base === undefined ? '' : base.subtitle, merged,
      '证据链断裂（' + this.chainCount() + '/3），指认不成立');
  }

  // ---------------- 指引 ----------------

  /** 关键状态提示：告诉玩家下一步该去哪 */
  nextHint(): string {
    if (this.store.endingId !== '') {
      return '本案已结案，可以查看结局或重开档案';
    }
    if (!this.store.hasClue(ClueId.READER)) {
      return '下一步：检查 B402 门口的门禁读卡器';
    }
    if (!this.store.hasClue(ClueId.LEDGER) || !this.store.hasClue(ClueId.CCTV)) {
      return '下一步：去图书馆档案室调阅台账与监控登记';
    }
    if (this.store.clues.length < 4) {
      return '下一步：再找 1 条线索，至少 4 条才能提交判断';
    }
    if (!this.store.hasFlag(Flag.CHEN_SHAKEN) && !this.store.hasFlag(Flag.CHEN_DENIED)) {
      return '下一步：到学生会办公室与陈砚对质';
    }
    return '证据链已具备，可以提交最终指认';
  }

  stageText(): string {
    return stageName(this.store.stage);
  }

  progress(): number {
    if (this.store.endingId !== '') {
      return 1;
    }
    return this.store.stage / GameStage.DONE;
  }
}