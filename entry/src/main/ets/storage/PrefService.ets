import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';

/** 偏好键名常量，集中管理 Preferences 的 key，避免页面与服务之间散落魔法字符串 */
export class PrefKey {
  static readonly LAST_AUTO_SAVE: string = 'last_auto_save_at';
  static readonly FONT_SCALE: string = 'font_scale';
  static readonly SHOW_HINT: string = 'show_hint';
  static readonly OPEN_COUNT: string = 'open_count';
}

/**
 * 轻量偏好存储（Preferences）：
 * 记录最近一次自动存档时间、字号、关键提示开关和启动次数，与 RDB 的存档槽互为补充。
 */
export class PrefService {
  private pref: preferences.Preferences | null = null;

  async init(context: common.Context): Promise<void> {
    if (this.pref !== null) {
      return;
    }
    this.pref = await preferences.getPreferences(context, 'misty_prefs');
  }

  isReady(): boolean {
    return this.pref !== null;
  }

  getNumber(key: string, defValue: number): number {
    const pref = this.pref;
    if (pref === null) {
      return defValue;
    }
    const value = pref.getSync(key, defValue);
    return typeof value === 'number' ? value : defValue;
  }

  getBool(key: string, defValue: boolean): boolean {
    const pref = this.pref;
    if (pref === null) {
      return defValue;
    }
    const value = pref.getSync(key, defValue);
    return typeof value === 'boolean' ? value : defValue;
  }

  async putNumber(key: string, value: number): Promise<void> {
    const pref = this.pref;
    if (pref === null) {
      return;
    }
    await pref.put(key, value);
    await pref.flush();
  }

  async putBool(key: string, value: boolean): Promise<void> {
    const pref = this.pref;
    if (pref === null) {
      return;
    }
    await pref.put(key, value);
    await pref.flush();
  }

  /** 启动次数自增，用于首页展示"第 N 次打开"这类真实状态 */
  async increaseOpenCount(): Promise<number> {
    const count = this.getNumber(PrefKey.OPEN_COUNT, 0) + 1;
    await this.putNumber(PrefKey.OPEN_COUNT, count);
    return count;
  }
}

export const prefService: PrefService = new PrefService();