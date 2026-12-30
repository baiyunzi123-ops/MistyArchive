/**
 * 迷雾档案 · 业务数据模型
 * 只描述"数据长什么样"，不含任何 UI 代码，便于单元测试与两人分工。
 */

/** 调查阶段：接案 -> 取证 -> 核验 -> 判断 -> 结案 */
export enum GameStage {
  ACCEPT = 0,
  COLLECT = 1,
  VERIFY = 2,
  JUDGE = 3,
  DONE = 4
}

/** 把阶段数值映射为界面上展示的中文阶段名；超出范围时回落为「已结案」 */
export function stageName(stage: number): string {
  if (stage <= GameStage.ACCEPT) {
    return '接案';
  }
  if (stage === GameStage.COLLECT) {
    return '现场取证';
  }
  if (stage === GameStage.VERIFY) {
    return '交叉核验';
  }
  if (stage === GameStage.JUDGE) {
    return '提交判断';
  }
  return '已结案';
}

/**
 * 线索编号常量，避免在剧情与测试里散落魔法字符串。
 * 编号与 StoryData.ets 中的线索定义一一对应，新增线索时需同步补充此处常量。
 */
export class ClueId {
  static readonly READER: string = 'c_reader';
  static readonly PAPER: string = 'c_paper';
  static readonly LEDGER: string = 'c_ledger';
  static readonly CCTV: string = 'c_cctv';
  static readonly CONTRADICTION: string = 'c_contradiction';
  static readonly SU_BACKUP: string = 'c_su_backup';

  static readonly ALL: string[] = [
    ClueId.READER, ClueId.PAPER, ClueId.LEDGER,
    ClueId.CCTV, ClueId.CONTRADICTION, ClueId.SU_BACKUP
  ];
}

/**
 * 关键标记：记录玩家的选择，后续节点与结局都用它做判断。
 * 标记只增不删，作为流程分支与条件判断的依据，不直接面向玩家展示。
 */
export class Flag {
  static readonly ACCEPTED: string = 'accepted';
  static readonly ASKED_WHY: string = 'asked_why';
  static readonly READER_DONE: string = 'reader_done';
  static readonly DESK_DONE: string = 'desk_done';
  static readonly LIN_DONE: string = 'lin_done';
  static readonly TRUST_LIN: string = 'trust_lin';
  static readonly PRESS_LIN: string = 'press_lin';
  static readonly LEDGER_DONE: string = 'ledger_done';
  static readonly CCTV_DONE: string = 'cctv_done';
  static readonly SU_OPEN: string = 'su_open';
  static readonly SU_CLOSED: string = 'su_closed';
  static readonly SU_DONE: string = 'su_done';
  static readonly CHEN_SHAKEN: string = 'chen_shaken';
  static readonly CHEN_DENIED: string = 'chen_denied';
}

/** 结局编号常量：与 StoryData.ets 中的两个结局定义一一对应，新增结局时需同步补充 */
export class EndingId {
  static readonly TRUTH: string = 'end_truth';
  static readonly WRONG: string = 'end_wrong';
}

/**
 * 进入节点或选择选项所需的条件。
 * cluesAll 全部具备、cluesAny 任一具备、flagsAll 全部满足、flagsNone 全部不满足、cluesMin 线索总数下限。
 */
export class Require {
  cluesAll: string[];
  cluesAny: string[];
  flagsAll: string[];
  flagsNone: string[];
  cluesMin: number;
  trustMin: number;

  constructor(cluesAll: string[], cluesAny: string[], flagsAll: string[], flagsNone: string[],
    cluesMin: number, trustMin: number) {
    this.cluesAll = cluesAll;
    this.cluesAny = cluesAny;
    this.flagsAll = flagsAll;
    this.flagsNone = flagsNone;
    this.cluesMin = cluesMin;
    this.trustMin = trustMin;
  }

  /** 无条件 */
  static none(): Require {
    return new Require([], [], [], [], 0, -99);
  }

  /** 需要某条线索 */
  static withClue(clueId: string): Require {
    return new Require([clueId], [], [], [], 0, -99);
  }

  /** 需要某条线索，且尚未做过某件事（用于隐藏"已经做过"的重复入口） */
  static withClueExcept(clueId: string, flag: string): Require {
    return new Require([clueId], [], [], [flag], 0, -99);
  }

  /** 需要已获得至少 n 条线索 */
  static withCluesMin(count: number): Require {
    return new Require([], [], [], [], count, -99);
  }

  /** 未执行过某标记 */
  static unlessFlag(flag: string): Require {
    return new Require([], [], [], [flag], 0, -99);
  }
}

/** 选项产生的效果 */
export class Effect {
  /** clue / trust / flag / stage / ending */
  kind: string;
  key: string;
  value: number;

  constructor(kind: string, key: string, value: number) {
    this.kind = kind;
    this.key = key;
    this.value = value;
  }

  static clue(clueId: string): Effect {
    return new Effect('clue', clueId, 0);
  }

  static trust(delta: number): Effect {
    return new Effect('trust', '', delta);
  }

  static flag(name: string): Effect {
    return new Effect('flag', name, 0);
  }

  static stage(stage: number): Effect {
    return new Effect('stage', '', stage);
  }

  static ending(endingId: string): Effect {
    return new Effect('ending', endingId, 0);
  }
}

/** 选项：tone 用于 UI 区分语气（normal / calm / danger / verify） */
export class Choice {
  id: string;
  label: string;
  detail: string;
  nextId: string;
  require: Require;
  effects: Effect[];
  tone: string;

  constructor(id: string, label: string, detail: string, nextId: string,
    require: Require, effects: Effect[], tone: string) {
    this.id = id;
    this.label = label;
    this.detail = detail;
    this.nextId = nextId;
    this.require = require;
    this.effects = effects;
    this.tone = tone;
  }
}

/** 事件节点：一个可交互的剧情片段 */
export class EventNode {
  id: string;
  sceneId: string;
  title: string;
  speaker: string;
  body: string;
  require: Require;
  onEnter: Effect[];
  choices: Choice[];
  /** 进入该节点后推进到的阶段，-1 表示不改变 */
  stageAfter: number;

  constructor(id: string, sceneId: string, title: string, speaker: string, body: string,
    require: Require, onEnter: Effect[], choices: Choice[], stageAfter: number) {
    this.id = id;
    this.sceneId = sceneId;
    this.title = title;
    this.speaker = speaker;
    this.body = body;
    this.require = require;
    this.onEnter = onEnter;
    this.choices = choices;
    this.stageAfter = stageAfter;
  }
}

/** 可探索场景 */
export class Scene {
  id: string;
  name: string;
  place: string;
  icon: string;
  brief: string;
  /** 该场景的主题色，UI 直接使用 */
  accent: string;

  constructor(id: string, name: string, place: string, icon: string, brief: string, accent: string) {
    this.id = id;
    this.name = name;
    this.place = place;
    this.icon = icon;
    this.brief = brief;
    this.accent = accent;
  }
}

/** 可查阅线索 */
export class Clue {
  id: string;
  title: string;
  category: string;
  place: string;
  summary: string;
  detail: string;
  /** 是否为指认陈砚的关键证据 */
  keyEvidence: boolean;

  constructor(id: string, title: string, category: string, place: string,
    summary: string, detail: string, keyEvidence: boolean) {
    this.id = id;
    this.title = title;
    this.category = category;
    this.place = place;
    this.summary = summary;
    this.detail = detail;
    this.keyEvidence = keyEvidence;
  }
}

/** 结局 */
export class Ending {
  id: string;
  title: string;
  badge: string;
  /** good / bad */
  tone: string;
  subtitle: string;
  paragraphs: string[];
  verdict: string;

  constructor(id: string, title: string, badge: string, tone: string, subtitle: string,
    paragraphs: string[], verdict: string) {
    this.id = id;
    this.title = title;
    this.badge = badge;
    this.tone = tone;
    this.subtitle = subtitle;
    this.paragraphs = paragraphs;
    this.verdict = verdict;
  }
}

/** 存档中的状态快照，JSON 结构固定，便于持久化 */
export interface StateDTO {
  nodeId?: string;
  sceneId?: string;
  stage?: number;
  trust?: number;
  clues?: string[];
  flags?: string[];
  endingId?: string;
  choiceCount?: number;
  startedAt?: number;
  updatedAt?: number;
  timeline?: string[];
}

/** 运行时完整状态，所有持久化都围绕它做快照/还原 */
export class GameState {
  nodeId: string = 'n01_brief';
  sceneId: string = 'lab';
  stage: number = 0;
  trust: number = 0;
  clues: string[] = [];
  flags: string[] = [];
  endingId: string = '';
  choiceCount: number = 0;
  startedAt: number = 0;
  updatedAt: number = 0;
  timeline: string[] = [];

  toJson(): string {
    return JSON.stringify(this);
  }

  /** 从 JSON 还原；字段缺失或类型异常时回落到安全默认值 */
  static fromJson(json: string): GameState {
    const state = new GameState();
    let dto: StateDTO | null = null;
    try {
      dto = JSON.parse(json) as StateDTO;
    } catch (error) {
      return state;
    }
    if (dto === null || dto === undefined) {
      return state;
    }
    state.nodeId = typeof dto.nodeId === 'string' && dto.nodeId.length > 0 ? dto.nodeId : state.nodeId;
    state.sceneId = typeof dto.sceneId === 'string' && dto.sceneId.length > 0 ? dto.sceneId : state.sceneId;
    state.stage = typeof dto.stage === 'number' ? dto.stage : 0;
    state.trust = typeof dto.trust === 'number' ? dto.trust : 0;
    state.clues = Array.isArray(dto.clues) ? dto.clues as string[] : [];
    state.flags = Array.isArray(dto.flags) ? dto.flags as string[] : [];
    state.endingId = typeof dto.endingId === 'string' ? dto.endingId : '';
    state.choiceCount = typeof dto.choiceCount === 'number' ? dto.choiceCount : 0;
    state.startedAt = typeof dto.startedAt === 'number' ? dto.startedAt : 0;
    state.updatedAt = typeof dto.updatedAt === 'number' ? dto.updatedAt : 0;
    state.timeline = Array.isArray(dto.timeline) ? dto.timeline as string[] : [];
    return state;
  }

  clone(): GameState {
    return GameState.fromJson(this.toJson());
  }
}

/** 存档槽摘要，供存档页列表使用 */
export class SlotInfo {
  slot: number;
  stage: number;
  trust: number;
  clueCount: number;
  endingId: string;
  summary: string;
  updatedAt: number;
  empty: boolean;

  constructor(slot: number, stage: number, trust: number, clueCount: number,
    endingId: string, summary: string, updatedAt: number, empty: boolean) {
    this.slot = slot;
    this.stage = stage;
    this.trust = trust;
    this.clueCount = clueCount;
    this.endingId = endingId;
    this.summary = summary;
    this.updatedAt = updatedAt;
    this.empty = empty;
  }

  static emptySlot(slot: number): SlotInfo {
    return new SlotInfo(slot, 0, 0, 0, '', '', 0, true);
  }
}