import { GameState } from '../model/GameModels';

/**
 * 运行时状态容器（单一数据源）。
 * 用 @Observed 装饰，页面通过 @State/@Link 观察字段变化驱动 UI 刷新；
 * 数组一律"整体替换"而不是原地 push，保证 ArkUI 能感知到变更。
 */
@Observed
export class GameStore {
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

  /** 最近获得的线索，用于界面上的浮层提示 */
  lastClueId: string = '';
  /** 每次获得线索自增，作为动画触发信号 */
  flashTick: number = 0;
  /** 是否已经从存档恢复 */
  restored: boolean = false;

  hasClue(clueId: string): boolean {
    return this.clues.indexOf(clueId) >= 0;
  }

  hasFlag(flag: string): boolean {
    return this.flags.indexOf(flag) >= 0;
  }

  addClue(clueId: string): boolean {
    if (this.hasClue(clueId)) {
      return false;
    }
    this.clues = this.clues.concat([clueId]);
    this.lastClueId = clueId;
    this.flashTick = this.flashTick + 1;
    return true;
  }

  addFlag(flag: string): void {
    if (!this.hasFlag(flag)) {
      this.flags = this.flags.concat([flag]);
    }
  }

  addTimeline(text: string): void {
    if (text.length === 0) {
      return;
    }
    const line = StoryClock.stamp() + '  ' + text;
    const next: string[] = this.timeline.concat([line]);
    this.timeline = next.length > 24 ? next.slice(next.length - 24) : next;
  }

  reset(): void {
    this.nodeId = 'n01_brief';
    this.sceneId = 'lab';
    this.stage = 0;
    this.trust = 0;
    this.clues = [];
    this.flags = [];
    this.endingId = '';
    this.choiceCount = 0;
    this.startedAt = Date.now();
    this.updatedAt = this.startedAt;
    this.timeline = [];
    this.lastClueId = '';
    this.flashTick = 0;
    this.restored = false;
  }

  applyState(state: GameState): void {
    this.nodeId = state.nodeId;
    this.sceneId = state.sceneId;
    this.stage = state.stage;
    this.trust = state.trust;
    this.clues = state.clues.slice();
    this.flags = state.flags.slice();
    this.endingId = state.endingId;
    this.choiceCount = state.choiceCount;
    this.startedAt = state.startedAt;
    this.updatedAt = state.updatedAt;
    this.timeline = state.timeline.slice();
    this.restored = true;
  }

  snapshot(): GameState {
    const state = new GameState();
    state.nodeId = this.nodeId;
    state.sceneId = this.sceneId;
    state.stage = this.stage;
    state.trust = this.trust;
    state.clues = this.clues.slice();
    state.flags = this.flags.slice();
    state.endingId = this.endingId;
    state.choiceCount = this.choiceCount;
    state.startedAt = this.startedAt;
    state.updatedAt = Date.now();
    state.timeline = this.timeline.slice();
    return state;
  }
}

/** 统一的"游戏内时间"刻度：按真实时间的时:分展示，方便 README 截图与测试复现 */
export class StoryClock {
  /** 取当前本地时间，格式化为 HH:mm；不做时区换算，仅用于时间线展示 */
  static stamp(): string {
    const now = new Date();
    const hour = now.getHours() < 10 ? '0' + now.getHours() : '' + now.getHours();
    const minute = now.getMinutes() < 10 ? '0' + now.getMinutes() : '' + now.getMinutes();
    return hour + ':' + minute;
  }
}