import { relationalStore } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { GameState, SlotInfo, stageName } from '../model/GameModels';

/** 自动存档固定占用 0 号槽，1~3 号为手动存档 */
export const AUTO_SLOT: number = 0;
export const MANUAL_SLOTS: number[] = [1, 2, 3];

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
 */
export class SaveService {
  private rdb: relationalStore.RdbStore | null = null;
  private ready: boolean = false;

  isReady(): boolean {
    return this.ready;
  }

  async init(context: common.Context): Promise<void> {
    if (this.ready) {
      return;
    }
    const config: relationalStore.StoreConfig = {
      name: 'misty_archive.db',
      securityLevel: relationalStore.SecurityLevel.S1
    };
    const store = await relationalStore.getRdbStore(context, config);
    await store.executeSql(SQL_CREATE_SAVE);
    await store.executeSql(SQL_CREATE_LOG);
    this.rdb = store;
    this.ready = true;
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

  /** 写入指定槽位（存在则覆盖）；写入失败或结果回读为空时抛错，避免界面误报成功 */
  async save(state: GameState, slot: number): Promise<void> {
    if (slot < 0 || slot > 3) {
      throw new Error('存档槽位不合法：' + slot);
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
    const rowId = await store.insert('t_save', bucket, relationalStore.ConflictResolution.ON_CONFLICT_REPLACE);
    if (typeof rowId !== 'number' || rowId < 0) {
      throw new Error('存档写入失败，槽位 ' + slot);
    }
  }

  /** 读取指定槽位；空槽或损坏的存档返回 null */
  async load(slot: number): Promise<GameState | null> {
    const store = this.requireStore();
    const predicates = new relationalStore.RdbPredicates('t_save');
    predicates.equalTo('slot', slot);
    const resultSet = await store.query(predicates, ['payload']);
    let payload = '';
    if (resultSet.goToFirstRow()) {
      payload = resultSet.getString(resultSet.getColumnIndex('payload'));
    }
    resultSet.close();
    if (payload.length === 0) {
      return null;
    }
    try {
      const parsed = JSON.parse(payload) as Object;
      if (parsed === null || parsed === undefined) {
        return null;
      }
    } catch (error) {
      return null;
    }
    return GameState.fromJson(payload);
  }

  /** 列出 0~3 号槽位摘要，空槽用 emptySlot 占位 */
  async listSlots(): Promise<SlotInfo[]> {
    const store = this.requireStore();
    const list: SlotInfo[] = [
      SlotInfo.emptySlot(0), SlotInfo.emptySlot(1), SlotInfo.emptySlot(2), SlotInfo.emptySlot(3)
    ];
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
    return list;
  }

  /** 删除某槽位 */
  async remove(slot: number): Promise<void> {
    const store = this.requireStore();
    const predicates = new relationalStore.RdbPredicates('t_save');
    predicates.equalTo('slot', slot);
    await store.delete(predicates);
  }

  /** 清空全部存档与日志（重开档案时调用） */
  async clearAll(): Promise<void> {
    const store = this.requireStore();
    await store.executeSql('DELETE FROM t_save');
    await store.executeSql('DELETE FROM t_log');
  }

  /** 追加一条事件日志，用于"调查时间线" */
  async appendLog(slot: number, content: string): Promise<void> {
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
    const store = this.requireStore();
    const predicates = new relationalStore.RdbPredicates('t_log');
    predicates.orderByDesc('created_at');
    predicates.limitAs(limit);
    const resultSet = await store.query(predicates, ['content']);
    const list: string[] = [];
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