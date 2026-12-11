import {
  Choice, Clue, ClueId, Effect, Ending, EndingId, EventNode, Flag, GameStage, Require, Scene
} from '../model/GameModels';

/**
 * 剧情数据源：3 个场景 / 12 个事件节点 / 6 条线索 / 2 个结局。
 * 所有分支都通过 Require + Effect 描述，引擎只负责解释这些数据。
 */

export function buildScenes(): Scene[] {
  return [
    new Scene('lab', '实验楼 B 座', '402 智能车实验室', '🔬',
      '案发现场。机柜被拉开，门禁读卡器还亮着绿灯。', '#E8C07A'),
    new Scene('archive', '图书馆档案室', '负一层 · 门禁台账与监控登记', '🗂',
      '所有刷卡记录和监控调阅签字，都锁在这间屋子里。', '#7FB3D5'),
    new Scene('office', '学生会办公室', '三楼 · 评审材料与举报信', '🖋',
      '举报信的原件、那台老式针式打印机，还有陈砚。', '#C9A0DC')
  ];
}

export function buildClues(): Clue[] {
  return [
    new Clue(ClueId.READER, '门禁刷卡碎片', '物证', 'B402 门口读卡器',
      '22:06:41，一张卡刷开了 B402，卡号 S2019-0417。',
      '读卡器的离线缓存里还留着最后一条记录：22:06:41，卡号 S2019-0417，权限校验通过。' +
        '这个编号不属于任何在校学生——它是 2019 级校友临时卡的格式。也就是说，案发前四分钟，' +
        '有人用一张早就该失效的卡进了实验室。', true),

    new Clue(ClueId.PAPER, '打印纸边角', '物证', '林澈工位',
      '半行残字"……抄袭，建议取消……"，页眉是学生会专用模板。',
      '纸是从一叠打印稿里抽出来的，边缘还留着半行字："……抄袭，建议取消参赛资格……"。' +
        '纸张抬头印着学生会的暗红色页眉。实验室那台喷墨打印机打不出这种页眉，' +
        '整个实验楼只有学生会办公室有一台老式针式打印机。', false),

    new Clue(ClueId.LEDGER, '门禁台账第 47 页', '书证', '档案室',
      'S2019-0417 由陈砚登记为"校友临时卡"，三个月前已注销。',
      '台账第 47 页，22:06 那一栏写着卡号 S2019-0417，备注"校友临时卡，已注销"，' +
        '经办人签字是陈砚。注销日期是三个月前——按规定，注销卡应当在系统中同步失效，' +
        '但它今晚仍然刷开了 B402。能绕过同步流程的，只有负责评审资格审核的人。', true),

    new Clue(ClueId.CCTV, '监控调阅登记', '书证', '档案室',
      '22:15，陈砚以学生会名义提走 B 座当晚的监控硬盘。',
      '监控调阅登记簿上，22:15 有人以学生会名义提走 B 座当晚的监控硬盘，签名潦草，' +
        '但"陈砚"两个字很好认。值班表显示他今晚本不该在楼里。' +
        '更巧的是，提走硬盘的时间，正好在断电恢复后的第五分钟。', true),

    new Clue(ClueId.CONTRADICTION, '林澈的行踪矛盾', '证言', 'B402 现场',
      '他说 22:10 才从宿舍赶来，门禁却显示他 22:06 就在楼里。',
      '被你追问后，林澈的声音低了下去："我……22:06 回来拿过充电器。"' +
        '他承认自己撒了谎，因为怕被当成破坏现场的人。他确实隐瞒了行踪，' +
        '但隐瞒的原因和 U 盘无关——他连机柜都没碰过。', false),

    new Clue(ClueId.SU_BACKUP, '苏晓的备用 U 盘', '证言', '档案室',
      '苏晓承认自己丢过一块 U 盘，还见过陈砚在档案室复印名单。',
      '苏晓摘下耳机，沉默了几秒："上周我的 U 盘也丢过一次，第二天又出现在桌上。"' +
        '她还想起一件事：上周五下午，陈砚在档案室复印过一份参赛名单，' +
        '复印机卡纸，她帮忙取出来的时候瞥见了"递补"两个字。', false)
  ];
}

export function buildNodes(): EventNode[] {
  return [
    // ---------------- 场景一：实验楼 B402 ----------------
    new EventNode('n01_brief', 'lab', '案发当夜', '林澈',
      '22:10，实验楼 B 座整层跳闸。等灯再亮起来，402 的机柜被人拉开，装着参赛源码的 U 盘不见了。\n\n' +
        '林澈堵在楼梯口，声音发抖："明天中午十二点就截止提交了。你是学生会的人，能不能……帮我查一下？"',
      Require.none(),
      [Effect.stage(GameStage.ACCEPT)],
      [
        new Choice('ch_accept', '接下这件事', '把今晚剩下的时间都押上去', 'n02_scene',
          Require.none(),
          [Effect.flag(Flag.ACCEPTED), Effect.stage(GameStage.COLLECT)], 'calm'),
        new Choice('ch_ask', '先问一句：为什么现在才找人', '先看清委托人，再决定要不要接', 'n02_scene',
          Require.none(),
          [Effect.flag(Flag.ACCEPTED), Effect.flag(Flag.ASKED_WHY), Effect.trust(1),
            Effect.stage(GameStage.COLLECT)], 'normal')
      ],
      1),

    new EventNode('n02_scene', 'lab', '现场 · B402', '现场',
      '机柜门半开，网线被拔掉一根。门口的读卡器还亮着微弱的绿灯，像什么都没发生过。\n\n' +
        '林澈的工位在窗边，一叠打印稿被风吹得翘起角。你还有时间，但不会太多。',
      Require.none(), [], [
        new Choice('ch_to_reader', '检查门禁读卡器', '离线缓存里也许还留着记录', 'n03_reader',
          Require.unlessFlag(Flag.READER_DONE), [], 'normal'),
        new Choice('ch_to_desk', '翻看林澈的工位', '那叠打印稿有点不对劲', 'n04_desk',
          Require.unlessFlag(Flag.DESK_DONE), [], 'normal'),
        new Choice('ch_to_lin', '找林澈单独谈谈', '他的眼神一直在躲', 'n05_lin',
          Require.unlessFlag(Flag.LIN_DONE), [], 'normal'),
        new Choice('ch_to_archive', '去图书馆档案室查门禁台账', '没有刷卡记录，问了也是白问', 'n06_archive',
          Require.withClue(ClueId.READER), [], 'verify')
      ],
      -1),

    new EventNode('n03_reader', 'lab', '读卡器缓存', '现场',
      '读卡器背后的维护口没有锁。你连上手持终端，缓存里只剩一条记录：\n\n' +
        '"22:06:41 · 卡号 S2019-0417 · 权限校验通过"\n\n' +
        '这个编号格式不是在校生。案发前四分钟，有人比林澈更早进了这间实验室。',
      Require.none(),
      [Effect.clue(ClueId.READER), Effect.flag(Flag.READER_DONE)],
      [
        new Choice('ch_reader_back', '回到现场', '还有别的地方没看', 'n02_scene',
          Require.none(), [], 'normal')
      ],
      -1),

    new EventNode('n04_desk', 'lab', '工位上的打印稿', '现场',
      '一叠参赛材料的边缘，露出半行被裁掉的残字："……抄袭，建议取消参赛资格……"\n\n' +
        '纸张抬头印着学生会的暗红色页眉。实验室的喷墨打印机打不出这种页眉——' +
        '整个实验楼，只有学生会办公室那台老式针式打印机做得到。',
      Require.none(),
      [Effect.clue(ClueId.PAPER), Effect.flag(Flag.DESK_DONE)],
      [
        new Choice('ch_desk_back', '回到现场', '把纸角收进证物袋', 'n02_scene',
          Require.none(), [], 'normal')
      ],
      -1),

    new EventNode('n05_lin', 'lab', '林澈的沉默', '林澈',
      '"我 22:10 才从宿舍跑过来的。"他说完就低下头，手指反复摩挲着钥匙串。\n\n' +
        '你手里如果有一份刷卡记录，这句话就站不住脚了。',
      Require.none(), [], [
        new Choice('ch_lin_trust', '先把现场看完，别急着怀疑', '信任是问出真话的前提', 'n02_scene',
          Require.none(),
          [Effect.flag(Flag.TRUST_LIN), Effect.flag(Flag.LIN_DONE), Effect.trust(1)], 'calm'),
        new Choice('ch_lin_press', '追问：门禁显示你 22:06 就在楼里', '用刷卡记录撬开他的嘴', 'n02_scene',
          Require.withClue(ClueId.READER),
          [Effect.clue(ClueId.CONTRADICTION), Effect.flag(Flag.PRESS_LIN), Effect.flag(Flag.LIN_DONE),
            Effect.trust(-1)], 'danger'),
        new Choice('ch_lin_later', '先不问了', '换个时间再谈', 'n02_scene',
          Require.none(),
          [Effect.flag(Flag.LIN_DONE)], 'normal')
      ],
      -1),

    // ---------------- 场景二：图书馆档案室 ----------------
    new EventNode('n06_archive', 'archive', '负一层 · 档案室', '档案室',
      '22:40，图书馆负一层只剩这一间还亮着灯。值班阿姨说，门禁台账要学生会的人签字才能调。\n\n' +
        '角落里，苏晓戴着耳机，面前摊着一本《嵌入式系统设计》。她是队里的硬件手，' +
        '也是唯一和林澈争保研名额的人。',
      Require.withClue(ClueId.READER),
      [Effect.stage(GameStage.VERIFY)],
      [
        new Choice('ch_to_ledger', '签字调阅门禁台账', '卡号必须落到具体的人', 'n07_ledger',
          Require.unlessFlag(Flag.LEDGER_DONE), [], 'normal'),
        new Choice('ch_to_cctv', '翻一翻监控调阅登记簿', '谁会主动提走当晚的硬盘', 'n08_cctv',
          Require.unlessFlag(Flag.CCTV_DONE), [], 'normal'),
        new Choice('ch_to_su', '坐到苏晓旁边聊聊', '她今晚一直在这里', 'n09_su',
          Require.unlessFlag(Flag.SU_DONE), [], 'calm'),
        new Choice('ch_archive_back', '回实验楼再看看机柜', '现场也许还有遗漏', 'n02_scene',
          Require.none(), [], 'normal'),
        new Choice('ch_to_office', '去学生会办公室找陈砚', '监控登记已经指向他了', 'n10_office',
          Require.withClue(ClueId.CCTV), [], 'verify')
      ],
      -1),

    new EventNode('n07_ledger', 'archive', '台账第 47 页', '档案室',
      '台账第 47 页，22:06 那一栏：卡号 S2019-0417，备注"校友临时卡，已注销"，经办人签字——陈砚。\n\n' +
        '注销日期是三个月前。按流程，注销卡应当立刻失效。可它今晚照样刷开了 B402。' +
        '能绕过同步流程的人，只可能是负责评审资格审核的人。',
      Require.none(),
      [Effect.clue(ClueId.LEDGER), Effect.flag(Flag.LEDGER_DONE)],
      [
        new Choice('ch_ledger_back', '回到档案室大厅', '登记簿还没翻', 'n06_archive',
          Require.none(), [], 'normal')
      ],
      -1),

    new EventNode('n08_cctv', 'archive', '监控调阅登记', '档案室',
      '登记簿最后一行写着：22:15，以学生会名义提走 B 座当晚监控硬盘，签名"陈砚"。\n\n' +
        '值班表贴在墙上：陈砚今晚不值班。而他提走硬盘的时间，正好是断电恢复后的第五分钟。',
      Require.none(),
      [Effect.clue(ClueId.CCTV), Effect.flag(Flag.CCTV_DONE)],
      [
        new Choice('ch_cctv_back', '回到档案室大厅', '还差最后一块拼图', 'n06_archive',
          Require.none(), [], 'normal')
      ],
      -1),

    new EventNode('n09_su', 'archive', '苏晓的耳机', '苏晓',
      '她摘下一边耳机，没有抬头："问吧，我知道你要问什么。"\n\n' +
        '窗外路灯把书页照得发白。她的手指停在"中断向量表"那一行，很久没有翻页。',
      Require.none(), [], [
        new Choice('ch_su_calm', '先问她最近怎么样', '她看起来比 U 盘更需要人问一句', 'n06_archive',
          Require.none(),
          [Effect.clue(ClueId.SU_BACKUP), Effect.flag(Flag.SU_OPEN), Effect.flag(Flag.SU_DONE),
            Effect.trust(1)], 'calm'),
        new Choice('ch_su_press', '直接问：U 盘是不是你拿的', '把话挑明，看她怎么反应', 'n06_archive',
          Require.none(),
          [Effect.flag(Flag.SU_CLOSED), Effect.flag(Flag.SU_DONE), Effect.trust(-1)], 'danger')
      ],
      -1),

    // ---------------- 场景三：学生会办公室 ----------------
    new EventNode('n10_office', 'office', '三楼 · 办公室', '陈砚',
      '办公室的门开着。陈砚在整理一叠评审材料，桌上那台老式针式打印机还带着余温。\n\n' +
        '公告栏上那封匿名举报信的原件，就压在他的键盘下面。',
      Require.withClue(ClueId.CCTV),
      [Effect.stage(GameStage.JUDGE)],
      [
        new Choice('ch_to_chen', '把监控调阅登记放到他桌上', '让他先开口', 'n11_chen',
          Require.none(), [], 'normal'),
        new Choice('ch_office_back', '回档案室再核一遍', '证据还不够硬', 'n06_archive',
          Require.none(), [], 'normal'),
        new Choice('ch_verdict_now', '不问了，直接提交指认', '线索已经够多，天亮前必须给个答案', 'n12_verdict',
          Require.withCluesMin(4), [], 'verify')
      ],
      -1),

    new EventNode('n11_chen', 'office', '陈砚的打印机', '陈砚',
      '他抬头看了你一眼，笑了一下："查得挺快。"\n\n' +
        '举报信原件从键盘下露出一个角。落款日期是案发前一天——那时候，U 盘还没有丢。' +
        '针式打印机的色带是暗红的，和你在工位捡到的那张纸角，一模一样。',
      Require.none(), [], [
        new Choice('ch_chen_press', '把台账和监控登记一起摊开', '三份证据，指向同一张注销卡', 'n10_office',
          Require.withClue(ClueId.LEDGER),
          [Effect.flag(Flag.CHEN_SHAKEN), Effect.trust(1)], 'danger'),
        new Choice('ch_chen_accuse', '直接说：是你拿的吧', '没有证据的指控，只会打草惊蛇', 'n10_office',
          Require.none(),
          [Effect.flag(Flag.CHEN_DENIED), Effect.trust(-1)], 'danger'),
        new Choice('ch_chen_leave', '先回去整理证据', '天快亮了', 'n10_office',
          Require.none(), [], 'normal')
      ],
      -1),

    new EventNode('n12_verdict', 'office', '指认', '你',
      '天快亮了。六张纸摊在桌上：刷卡碎片、纸角、台账、监控登记、两段证言。\n\n' +
        '你只能指认一个人，并给出完整的证据链。选错，明天中午的提交名单上就不会再有这支队伍。',
      Require.withCluesMin(4), [], [
        new Choice('ch_verdict_chen', '指认陈砚：他用注销卡进过 B402', '证据链：门禁碎片 + 台账 + 监控登记，缺一不可', '',
          Require.withClue(ClueId.READER),
          [Effect.ending(EndingId.TRUTH)], 'verify'),
        new Choice('ch_verdict_lin', '指认林澈：他隐瞒了 22:06 的行踪', '他撒了谎，但撒谎不等于偷窃', '',
          Require.none(),
          [Effect.ending(EndingId.WRONG)], 'danger'),
        new Choice('ch_verdict_su', '指认苏晓：她有动机，也丢过 U 盘', '动机从来不等于证据', '',
          Require.none(),
          [Effect.ending(EndingId.WRONG)], 'danger')
      ],
      -1)
  ];
}

export function buildEndings(): Ending[] {
  return [
    new Ending(EndingId.TRUTH, '清晨的第一份报告', '真相结局', 'good',
      '07:12，实验楼天台。你把证据链一条一条摆完，陈砚没有再笑。',
      [
        '注销卡是他三个月前留的。按规定该上交销毁，他把它留在了抽屉最里层，' +
          '又在系统里做了一次"延迟同步"。断电不是意外——他在 22:10 拉下了 B 座的闸，' +
          '好让监控在那十九分钟里什么都记不下来。',
        '举报信是提前写好的。只要队伍被取消资格，递补名额就会落到他表弟那一组。' +
          '他算准了时间，却没算到读卡器会在本地缓存里留下一条记录。',
        '学院当天撤销了递补流程，参赛队在中午十二点前重新提交了源码。陈砚被停职接受调查，' +
          '那张注销卡和调阅登记一起被封进了档案袋。'
      ],
      '证据链完整，指认成立。'),

    new Ending(EndingId.WRONG, '无人认领的举报信', '误判结局', 'bad',
      '天亮之前，你交出了一个名字。举报信生效了，真相没有。',
      [
        '学院按流程取消了参赛资格。中午十二点，提交入口关闭，队伍的作品没有出现在名单上。' +
          '被指认的人在办公室里坐了很久，最后只说了一句："我知道了。"',
        '半年后，学校清理旧仓库，在一台报废的硬盘录像机里找到了 B 座那晚的备份。' +
          '画面里，一个穿深色外套的人在 22:06 刷开了 B402。可那时候，调查早已结案。',
        '档案袋上写着四个字：无人认领。你偶尔会想起那半行被裁掉的"……抄袭，建议取消……"，' +
          '以及自己当时为什么没有再等一等。'
      ],
      '证据链断裂，指认不成立。')
  ];
}