import { describe, it, expect, beforeAll, beforeEach } from '@ohos/hypium';
import { abilityDelegatorRegistry } from '@kit.TestKit';
import { ClueId, GameStage, GameState } from '../../../main/ets/model/GameModels';
import { AUTO_SLOT, saveService } from '../../../main/ets/storage/SaveService';
import { PrefKey, prefService } from '../../../main/ets/storage/PrefService';

/**
 * 成员 B 负责：RDB 存档槽 + Preferences 偏好的持久化验证。
 * 在真机/模拟器上运行（ohosTest），覆盖正常写入读取、覆盖与空槽边界、非法槽位异常。
 */
export default function persistenceTest() {
  describe('Persistence', () => {
    const context = abilityDelegatorRegistry.getAbilityDelegator().getAppContext();

    beforeAll(async () => {
      await saveService.init(context);
      await prefService.init(context);
    });

    beforeEach(async () => {
      await saveService.clearAll();
    });

    // save_01 正常路径：写入 1 号槽后能原样读回，列表里能看到摘要（正常）
    it('save_01_round_trip', 0, async () => {
      const state = makeState(2);
      await saveService.save(state, 1);
      const loaded = await saveService.load(1);
      expect(loaded !== null).assertTrue();
      if (loaded !== null) {
        expect(loaded.nodeId).assertEqual('n06_archive');
        expect(loaded.stage).assertEqual(GameStage.VERIFY);
        expect(loaded.trust).assertEqual(2);
        expect(loaded.clues.length).assertEqual(2);
        expect(loaded.flags.length).assertEqual(1);
      }
      const slots = await saveService.listSlots();
      expect(slots[1].empty).assertFalse();
      expect(slots[1].clueCount).assertEqual(2);
      expect(slots[1].summary).assertContain('线索');
    });

    // save_02 边界：同一槽位重复写入会覆盖而不是追加；自动槽 0 与手动槽互不影响（边界）
    it('save_02_overwrite_slot', 0, async () => {
      await saveService.save(makeState(2), AUTO_SLOT);
      const full = makeState(6);
      full.stage = GameStage.JUDGE;
      await saveService.save(full, AUTO_SLOT);
      const auto = await saveService.load(AUTO_SLOT);
      expect(auto !== null).assertTrue();
      if (auto !== null) {
        expect(auto.clues.length).assertEqual(6);
        expect(auto.stage).assertEqual(GameStage.JUDGE);
      }
      const slots = await saveService.listSlots();
      expect(slots[AUTO_SLOT].clueCount).assertEqual(6);
      expect(slots[1].empty).assertTrue();
    });

    // save_03 异常：空槽读取返回 null；非法槽位（99）写入抛出错误且不产生脏数据（异常）
    it('save_03_empty_and_invalid_slot', 0, async () => {
      const empty = await saveService.load(3);
      expect(empty === null).assertTrue();

      let thrown = false;
      try {
        await saveService.save(makeState(1), 99);
      } catch (error) {
        thrown = true;
      }
      expect(thrown).assertTrue();
      const slots = await saveService.listSlots();
      for (let i = 0; i < slots.length; i++) {
        expect(slots[i].empty).assertTrue();
      }
    });

    // save_04 日志与删除：事件日志按时间倒序读回，删除槽位后重新变空（正常 + 清理）
    it('save_04_log_and_remove', 0, async () => {
      await saveService.appendLog(AUTO_SLOT, '第一现场');
      await saveService.appendLog(AUTO_SLOT, '档案室');
      const logs = await saveService.recentLogs(2);
      expect(logs.length).assertEqual(2);
      expect(logs[0]).assertEqual('档案室');

      await saveService.save(makeState(3), 2);
      await saveService.remove(2);
      const loaded = await saveService.load(2);
      expect(loaded === null).assertTrue();
    });

    // save_05 Preferences：写入后读回一致，未写入的键返回默认值（正常 + 边界）
    it('save_05_preferences', 0, async () => {
      await prefService.putNumber(PrefKey.FONT_SCALE, 1.15);
      await prefService.putBool(PrefKey.SHOW_HINT, false);
      expect(prefService.getNumber(PrefKey.FONT_SCALE, 1)).assertEqual(1.15);
      expect(prefService.getBool(PrefKey.SHOW_HINT, true)).assertFalse();
      expect(prefService.getNumber('not_exists_key', 7)).assertEqual(7);
      expect(prefService.getBool('not_exists_key', true)).assertTrue();
    });
  });
}

/** 构造一条含 2 条或 6 条线索的存档状态 */
function makeState(clueCount: number): GameState {
  const state = new GameState();
  state.nodeId = 'n06_archive';
  state.sceneId = 'archive';
  state.stage = GameStage.VERIFY;
  state.trust = 2;
  state.clues = clueCount >= 6
    ? [ClueId.READER, ClueId.PAPER, ClueId.LEDGER, ClueId.CCTV, ClueId.CONTRADICTION, ClueId.SU_BACKUP]
    : [ClueId.READER, ClueId.LEDGER];
  state.flags = ['reader_done'];
  state.choiceCount = 4;
  state.startedAt = 1000;
  state.updatedAt = 2000;
  state.timeline = ['22:10  接受调查'];
  return state;
}