import { describe, it, expect, beforeEach } from '@ohos/hypium';
import { GameStore } from '../main/ets/engine/GameStore';
import { ChoiceView, StoryEngine } from '../main/ets/engine/StoryEngine';
import { ClueId, EndingId, Flag, GameStage, GameState } from '../main/ets/model/GameModels';
import { enterArchive, newEngine, playFullTruth, takeArchiveClues, takeReaderClue } from './Fixtures';

/**
 * 成员 A（郁佳琦）负责：剧情引擎的初始化、线索获取与条件锁定。
 * 覆盖：正常流程、边界（未取证就想去档案室）、选择对后续节点的真实影响。
 */
export default function storyEngineTest() {
  describe('StoryEngine', () => {
    let engine: StoryEngine = newEngine();

    beforeEach(() => {
      engine = newEngine();
    });

    // engine_01 初始状态：停留在接案节点，0 条线索，阶段为接案（正常）
    it('engine_01_initial_state', 0, () => {
      const store: GameStore = engine.store;
      expect(store.nodeId).assertEqual('n01_brief');
      expect(store.stage).assertEqual(GameStage.ACCEPT);
      expect(store.clues.length).assertEqual(0);
      expect(store.trust).assertEqual(0);
      expect(engine.currentScene().id).assertEqual('lab');
    });

    // engine_02 线索驱动解锁：拿到门禁碎片后才出现"去档案室"，进入后阶段推进到核验（正常）
    it('engine_02_clue_unlocks_archive', 0, () => {
      engine.choose('ch_accept');
      // 接案后进入现场，此时"去档案室"应处于锁定状态
      let archiveChoice = findChoice(engine, 'ch_to_archive');
      expect(archiveChoice.unlocked).assertFalse();
      expect(archiveChoice.reason).assertContain('门禁刷卡碎片');

      engine.choose('ch_to_reader');
      expect(engine.store.hasClue(ClueId.READER)).assertTrue();
      engine.choose('ch_reader_back');

      archiveChoice = findChoice(engine, 'ch_to_archive');
      expect(archiveChoice.unlocked).assertTrue();

      const result = engine.choose('ch_to_archive');
      expect(result.ok).assertTrue();
      expect(engine.store.nodeId).assertEqual('n06_archive');
      expect(engine.store.stage).assertEqual(GameStage.VERIFY);
    });

    // engine_03 越级选择被拒绝：没取证直接去档案室，返回失败且节点保持不变（边界）
    it('engine_03_locked_choice_rejected', 0, () => {
      engine.choose('ch_accept');
      const before = engine.store.nodeId;
      const result = engine.choose('ch_to_archive');
      expect(result.ok).assertFalse();
      expect(result.message).assertContain('条件不足');
      expect(engine.store.nodeId).assertEqual(before);
      expect(engine.store.clues.length).assertEqual(0);
    });

    // engine_04 选择改变后续：追问林澈会掉信任但换来"行踪矛盾"线索（正常 + 分支）
    it('engine_04_press_lin_costs_trust', 0, () => {
      takeReaderClue(engine);
      engine.choose('ch_to_lin');
      expect(findChoice(engine, 'ch_lin_press').unlocked).assertTrue();
      engine.choose('ch_lin_press');
      expect(engine.store.hasClue(ClueId.CONTRADICTION)).assertTrue();
      expect(engine.store.trust).assertEqual(-1);
      expect(engine.store.hasFlag(Flag.PRESS_LIN)).assertTrue();
    });

    // engine_05 真相结局：三证齐全 + 旁证，指认陈砚进入真相结局（正常）
    it('engine_05_truth_ending', 0, () => {
      playFullTruth(engine);
      const store: GameStore = engine.store;
      expect(store.endingId).assertEqual(EndingId.TRUTH);
      expect(store.stage).assertEqual(GameStage.DONE);
      expect(engine.chainCount()).assertEqual(3);
      expect(store.clues.length).assertEqual(6);
      const ending = engine.resolveEnding(EndingId.TRUTH, 'chen');
      expect(ending.tone).assertEqual('good');
      expect(ending.verdict).assertContain('3/3');
    });

    // engine_06 证据不足的误判：缺台账时指认陈砚，结局降级为误判（异常路径）
    it('engine_06_ending_downgraded', 0, () => {
      takeReaderClue(engine);
      engine.choose('ch_to_desk');
      engine.choose('ch_desk_back');
      engine.choose('ch_to_archive');
      engine.choose('ch_to_cctv');
      engine.choose('ch_cctv_back');
      engine.choose('ch_to_su');
      engine.choose('ch_su_calm');
      expect(engine.chainCount()).assertEqual(2);
      expect(engine.store.clues.length).assertEqual(4);
      const result = engine.choose('ch_to_office');
      expect(result.ok).assertTrue();
      engine.choose('ch_verdict_now');
      const verdict = engine.choose('ch_verdict_chen');
      expect(verdict.ok).assertTrue();
      expect(verdict.ending !== null).assertTrue();
      expect(engine.store.endingId).assertEqual(EndingId.WRONG);
    });

    // engine_07 存档快照还原：状态序列化后字段一致，损坏 JSON 回落默认值（边界）
    it('engine_07_state_round_trip', 0, () => {
      takeArchiveClues(engine);
      const snapshot: GameState = engine.snapshot();
      const json = snapshot.toJson();
      const restored = GameState.fromJson(json);
      expect(restored.nodeId).assertEqual(snapshot.nodeId);
      expect(restored.clues.length).assertEqual(snapshot.clues.length);
      expect(restored.stage).assertEqual(snapshot.stage);

      const broken = GameState.fromJson('{not-a-json');
      expect(broken.nodeId).assertEqual('n01_brief');
      expect(broken.clues.length).assertEqual(0);
    });
  });
}

function findChoice(engine: StoryEngine, choiceId: string): ChoiceView {
  const list = engine.visibleChoices();
  for (let i = 0; i < list.length; i++) {
    if (list[i].choice.id === choiceId) {
      return list[i];
    }
  }
  throw new Error('选项不存在：' + choiceId);
}