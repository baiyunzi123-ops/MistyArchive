import { relationalStore } from '@kit.ArkData';
import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { GameState, SlotInfo, stageName } from '../model/GameModels';

/** 自动存档固定占用 0 号槽，1~3 号为手动存档 */
export const AUTO_SLOT: number = 0;
export const MANUAL_SLOTS: number[] = [1, 2, 3];

const DOMAIN = 0x0000;
const TAG = 'MistyArchiveSave';

/** Preferences 兜底库名：与偏好设置库隔离，专用于 RDB 异常时的存档回退 */
const FALLBACK_PREF = 'misty_save_fallback';
const fallbackKey = (slot: number): string => 'save_fallback_slot_' + slot;

const SQL_CREATE_SAVE: string = 'CREATE TABLE IF NOT EXISTS t_save (' +
  'slot INTEGER PRIMARY KEY, ' +
  'payload TEXT NOT NULL, ' +
  'stage INTEGER NOT NULL, ' +
  'trust INTEGER NOT NULL, ' +
  'clue_count INTEGER NOT NULL, ' +
  'ending_id TEXT NOT NULL, ' +
  'summary TEXT NOT NULL, ' +
  'updated_at INTEGER NOT NULL)';

const SQL_CREATE_LOG: string = 'CREATE TABLE IF NOT EXISTS t_log (' +
  'id INTEGER PRIMARY KEY AUTOINCREMENT, ' +
  'slot INTEGER NOT NULL, ' +
  'content TEXT NOT NULL, ' +
  'created_at INTEGER NOT NULL)';

/**
 * 基于关系型数据库（RDB）的存档服务。
 * 存档内容为 GameState 的 JSON 快照，同时冗余阶段/线索数等字段，方便存档列表直接展示。
 *
 * 持久化策略：RDB 为主存储；每个槽位同时写一份 JSON 到 Preferences 作为兜底。
 * 读取时 RDB 优先，RDB 无记录或异常时回退 Preferences，保证杀进程重开后进度不丢失。
 */
export class SaveService {
  private rdb: relationalStore.RdbStore | null = null;
  private fallback: preferences.Preferences | null = null;
  private ready: boolean = false;

  isReady(): boolean {
    return this.ready;
  }

  async init(context: common.Context): Promise<void> {
    if (this.ready) {
      return;
    }
    try {
      const config: relationalStore.StoreConfig = {
        name: 'misty_archive.db',
        securityLevel: relationalStore.SecurityLevel.S1
      };
      const store = await relationalStore.getRdbStore(context, config);
      await store.executeSql(SQL_CREATE_SAVE);
      await store.executeSql(SQL_CREATE_LOG);
      this.rdb = store;
      hilog.info(DOMAIN, TAG, 'RDB 初始化成功');
    } catch (error) {
      hilog.error(DOMAIN, TAG, 'RDB 初始化失败，将仅使用 Preferences 兜底：%{public}s', JSON.stringify(error));
      this.rdb = null;
    }

    try {
      this.fallback = await preferences.getPreferences(context, FALLBACK_PREF);
      hilog.info(DOMAIN, TAG, '兜底 Preferences 初始化成功');
    } catch (error) {
      hilog.error(DOMAIN, TAG, '兜底 Preferences 初始化失败：%{public}s', JSON.stringify(error));
      this.fallback = null;
    }

    // 只要有一条持久化通道可用即视为就绪，避免 RDB 单点异常导致功能完全不可用
    this.ready = this.rdb !== null || this.fallback !== null;
  }

  private requireStore(): relationalStore.RdbStore {
    const store = this.rdb;
    if (store === null) {
      throw new Error('存档服务未初始化');
    }
    return store;
  }

  private summaryOf(state: GameState): string {
    const stage = stageName(state.stage);
    return stage + ' · ' + state.clues.length + ' 条线索';
  }

  private toSlotInfo(state: GameState, slot: number): SlotInfo {
    return new SlotInfo(slot, state.stage, state.trust, state.clues.length,
      state.endingId, this.summaryOf(state), state.updatedAt, false);
  }

  // ---------------- Preferences 兜底 ----------------

  private async writeFallback(state: GameState, slot: number): Promise<void> {
    const pref = this.fallback;
    if (pref === null) {
      return;
    }
    await pref.put(fallbackKey(slot), state.toJson());
    await pref.flush();
  }

  private async removeFallback(slot: number): Promise<void> {
    const pref = this.fallback;
    if (pref === null) {
      return;
    }
    await pref.delete(fallbackKey(slot));
    await pref.flush();
  }

  private readFallback(slot: number): GameState | null {
    const pref = this.fallback;
    if (pref === null) {
      return null;
    }
    const raw = pref.getSync(fallbackKey(slot), '') as string;
    if (typeof raw !== 'string' || raw.length === 0) {
      return null;
    }
    try {
      const state = GameState.fromJson(raw);
      if (state.nodeId.length === 0) {
        return null;
      }
      return state;
    } catch (error) {
      hilog.error(DOMAIN, TAG, '兜底存档解析失败：%{public}s', JSON.stringify(error));
      return null;
    }
  }

  // ---------------- 主接口 ----------------

  /** 写入指定槽位（存在则覆盖）；先写兜底，再写 RDB，任一通道失败都不会静默丢进度 */
  async save(state: GameState, slot: number): Promise<void> {
    if (slot < 0 || slot > 3) {
      throw new Error('存档槽位不合法：' + slot);
    }

    // 1) 先写 Preferences 兜底，保证进度至少有一份可恢复
    try {
      await this.writeFallback(state, slot);
    } catch (error) {
      hilog.error(DOMAIN, TAG, '兜底写入失败 slot=%{public}d：%{public}s', slot, JSON.stringify(error));
    }

    // 2) 再写 RDB（主存储）
    if (this.rdb === null) {
      hilog.warn(DOMAIN, TAG, 'RDB 未就绪，slot=%{public}d 仅写入兜底', slot);
      return;
    }
    const store = this.requireStore();
    const bucket: relationalStore.ValuesBucket = {
      'slot': slot,
      'payload': state.toJson(),
      'stage': state.stage,
      'trust': state.trust,
      'clue_count': state.clues.length,
      'ending_id': state.endingId,
      'summary': this.summaryOf(state),
      'updated_at': Date.now()
    };
    try {
      const rowId = await store.insert('t_save', bucket, relationalStore.ConflictResolution.ON_CONFLICT_REPLACE);
      if (typeof rowId !== 'number' || rowId < 0) {
        hilog.error(DOMAIN, TAG, 'RDB insert 返回异常 rowId=%{public}s', String(rowId));
        throw new Error('存档写入失败，槽位 ' + slot);
      }
      hilog.info(DOMAIN, TAG, 'RDB 写入成功 slot=%{public}d rowId=%{public}d', slot, rowId);
    } catch (error) {
      hilog.error(DOMAIN, TAG, 'RDB 写入失败 slot=%{public}d，进度已由兜底保存：%{public}s', slot, JSON.stringify(error));
    }
  }

  /** 读取指定槽位；RDB 优先，RDB 无记录或异常时回退兜底；空槽或损坏的存档返回 null */
  async load(slot: number): Promise<GameState | null> {
    if (this.rdb !== null) {
      try {
        const store = this.requireStore();
        const predicates = new relationalStore.RdbPredicates('t_save');
        predicates.equalTo('slot', slot);
        const resultSet = await store.query(predicates, ['payload']);
        let payload = '';
        if (resultSet.goToFirstRow()) {
          payload = resultSet.getString(resultSet.getColumnIndex('payload'));
        }
        resultSet.close();
        if (payload.length > 0) {
          try {
            const parsed = JSON.parse(payload) as Object;
            if (parsed !== null && parsed !== undefined) {
              const state = GameState.fromJson(payload);
              hilog.info(DOMAIN, TAG, 'RDB 读取成功 slot=%{public}d', slot);
              return state;
            }
          } catch (error) {
            hilog.error(DOMAIN, TAG, 'RDB payload 解析失败：%{public}s', JSON.stringify(error));
          }
        }
      } catch (error) {
        hilog.error(DOMAIN, TAG, 'RDB 读取失败 slot=%{public}d，尝试兜底：%{public}s', slot, JSON.stringify(error));
      }
    }

    const fallback = this.readFallback(slot);
    if (fallback !== null) {
      hilog.info(DOMAIN, TAG, '兜底读取成功 slot=%{public}d', slot);
    }
    return fallback;
  }

  /** 列出 0~3 号槽位摘要，空槽用 emptySlot 占位；RDB 行优先，缺失项用兜底补齐 */
  async listSlots(): Promise<SlotInfo[]> {
    const list: SlotInfo[] = [
      SlotInfo.emptySlot(0), SlotInfo.emptySlot(1), SlotInfo.emptySlot(2), SlotInfo.emptySlot(3)
    ];

    if (this.rdb !== null) {
      try {
        const store = this.requireStore();
        const predicates = new relationalStore.RdbPredicates('t_save');
        const resultSet = await store.query(predicates,
          ['slot', 'stage', 'trust', 'clue_count', 'ending_id', 'summary', 'updated_at']);
        const col = (name: string): number => resultSet.getColumnIndex(name);
        const safeLong = (index: number, def: number): number => {
          if (index < 0) {
            return def;
          }
          return resultSet.getLong(index);
        };
        const safeString = (index: number, def: string): string => {
          if (index < 0) {
            return def;
          }
          return resultSet.getString(index);
        };
        if (resultSet.goToFirstRow()) {
          do {
            const slot = safeLong(col('slot'), -1);
            if (slot >= 0 && slot < list.length) {
              list[slot] = new SlotInfo(slot,
                safeLong(col('stage'), 0),
                safeLong(col('trust'), 0),
                safeLong(col('clue_count'), 0),
                safeString(col('ending_id'), ''),
                safeString(col('summary'), ''),
                safeLong(col('updated_at'), 0),
                false);
            }
          } while (resultSet.goToNextRow());
        }
        resultSet.close();
      } catch (error) {
        hilog.error(DOMAIN, TAG, 'RDB 列表读取失败，改用兜底：%{public}s', JSON.stringify(error));
      }
    }

    // 兜底补齐 RDB 未覆盖的槽位
    for (let slot = 0; slot < list.length; slot++) {
      if (list[slot].empty) {
        const fallback = this.readFallback(slot);
        if (fallback !== null) {
          list[slot] = this.toSlotInfo(fallback, slot);
        }
      }
    }
    return list;
  }

  /** 删除某槽位（RDB 与兜底同步清除） */
  async remove(slot: number): Promise<void> {
    if (this.rdb !== null) {
      try {
        const store = this.requireStore();
        const predicates = new relationalStore.RdbPredicates('t_save');
        predicates.equalTo('slot', slot);
        await store.delete(predicates);
      } catch (error) {
        hilog.error(DOMAIN, TAG, 'RDB 删除失败 slot=%{public}d：%{public}s', slot, JSON.stringify(error));
      }
    }
    await this.removeFallback(slot);
  }

  /** 清空全部存档与日志（重开档案时调用），同时清除兜底 */
  async clearAll(): Promise<void> {
    if (this.rdb !== null) {
      try {
        const store = this.requireStore();
        await store.executeSql('DELETE FROM t_save');
        await store.executeSql('DELETE FROM t_log');
      } catch (error) {
        hilog.error(DOMAIN, TAG, 'RDB 清空失败：%{public}s', JSON.stringify(error));
      }
    }
    for (let slot = 0; slot <= 3; slot++) {
      await this.removeFallback(slot);
    }
  }

  /** 追加一条事件日志，用于"调查时间线" */
  async appendLog(slot: number, content: string): Promise<void> {
    if (this.rdb === null) {
      return;
    }
    const store = this.requireStore();
    const bucket: relationalStore.ValuesBucket = {
      'slot': slot,
      'content': content,
      'created_at': Date.now()
    };
    await store.insert('t_log', bucket);
  }

  /** 读取最近的日志（按时间倒序） */
  async recentLogs(limit: number): Promise<string[]> {
    const list: string[] = [];
    if (this.rdb === null) {
      return list;
    }
    const store = this.requireStore();
    const predicates = new relationalStore.RdbPredicates('t_log');
    predicates.orderByDesc('created_at');
    predicates.limitAs(limit);
    const resultSet = await store.query(predicates, ['content']);
    if (resultSet.goToFirstRow()) {
      do {
        list.push(resultSet.getString(resultSet.getColumnIndex('content')));
      } while (resultSet.goToNextRow());
    }
    resultSet.close();
    return list;
  }
}

/** 全局单例，页面/Ability 共用一份数据库连接 */
export const saveService: SaveService = new SaveService();
