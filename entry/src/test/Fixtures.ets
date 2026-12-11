import { GameStore } from '../main/ets/engine/GameStore';
import { StoryEngine } from '../main/ets/engine/StoryEngine';

/**
 * 测试夹具：把常用流程封装成函数，避免每个用例重复点一遍剧情。
 * 返回 engine，便于断言"线索与选择真的改变了后续节点"。
 */
export function newEngine(): StoryEngine {
  const store = new GameStore();
  const engine = new StoryEngine(store);
  engine.reset();
  return engine;
}

/** 接案 -> 现场 -> 读卡器（获得门禁碎片）-> 回到现场 */
export function takeReaderClue(engine: StoryEngine): void {
  engine.choose('ch_accept');
  engine.choose('ch_to_reader');
  engine.choose('ch_reader_back');
}

/** 从现场进入档案室（需要门禁碎片） */
export function enterArchive(engine: StoryEngine): void {
  takeReaderClue(engine);
  engine.choose('ch_to_archive');
}

/** 档案室拿齐台账与监控登记 */
export function takeArchiveClues(engine: StoryEngine): void {
  enterArchive(engine);
  engine.choose('ch_to_ledger');
  engine.choose('ch_ledger_back');
  engine.choose('ch_to_cctv');
  engine.choose('ch_cctv_back');
}

/** 一条能走到真相结局的完整路线（六条线索全收） */
export function playFullTruth(engine: StoryEngine): void {
  engine.choose('ch_accept');
  engine.choose('ch_to_reader');
  engine.choose('ch_reader_back');
  engine.choose('ch_to_desk');
  engine.choose('ch_desk_back');
  engine.choose('ch_to_lin');
  engine.choose('ch_lin_press');
  engine.choose('ch_to_archive');
  engine.choose('ch_to_ledger');
  engine.choose('ch_ledger_back');
  engine.choose('ch_to_cctv');
  engine.choose('ch_cctv_back');
  engine.choose('ch_to_su');
  engine.choose('ch_su_calm');
  engine.choose('ch_to_office');
  engine.choose('ch_to_chen');
  engine.choose('ch_chen_press');
  engine.choose('ch_verdict_now');
  engine.choose('ch_verdict_chen');
}