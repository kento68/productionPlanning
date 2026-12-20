-- 作業表の分類別テンプレートを各工場の計画DBへ追加する。
-- 既存の割当・テンプレートは更新しない。無効化済みの同名候補も再登録しない。
-- 実行先は production_schedule_shiga / production_schedule_shiga_rubber / production_schedule_yamaguchi。
INSERT INTO daily_board_templates (category, label, created_by)
SELECT seed.category, seed.label, 'SYSTEM'
FROM (
    -- 段取り：計画開始前後に必要な作業を区別する。
    SELECT 'SETUP' AS category, '材料替え' AS label UNION ALL
    SELECT 'SETUP', '金型交換' UNION ALL
    SELECT 'SETUP', '金型清掃' UNION ALL
    SELECT 'SETUP', '条件設定・試運転' UNION ALL
    SELECT 'SETUP', '生産終了後の清掃' UNION ALL
    -- 品質確認：確認対象を明示し、実施漏れを防ぐ。
    SELECT 'QUALITY', '外観確認' UNION ALL
    SELECT 'QUALITY', '寸法測定' UNION ALL
    SELECT 'QUALITY', '色調確認' UNION ALL
    SELECT 'QUALITY', '異物混入確認' UNION ALL
    SELECT 'QUALITY', '測定記録確認' UNION ALL
    -- 注意事項：作業中に特に確認する内容を選べるようにする。
    SELECT 'NOTICE', '材料ロット確認' UNION ALL
    SELECT 'NOTICE', '金型温度確認' UNION ALL
    SELECT 'NOTICE', '設備異常確認' UNION ALL
    SELECT 'NOTICE', '不良発生時の報告' UNION ALL
    SELECT 'NOTICE', '安全確認' UNION ALL
    -- 引継ぎ：次の担当者へ伝える情報を具体化する。
    SELECT 'HANDOFF', '残数量を共有' UNION ALL
    SELECT 'HANDOFF', '不良内容を共有' UNION ALL
    SELECT 'HANDOFF', '設備状態を共有' UNION ALL
    SELECT 'HANDOFF', '材料残量を共有' UNION ALL
    SELECT 'HANDOFF', '次工程への連絡'
) AS seed
WHERE NOT EXISTS (
    SELECT 1 FROM daily_board_templates AS current_template
    WHERE current_template.category = seed.category
      AND current_template.label = seed.label
);
