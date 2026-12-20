-- 対象: shiga_rubber。必ずDB名を確認してから実行してください。
USE `production_schedule_shiga_rubber`;
-- 工場別の計画DBを選んで実行すること。計画・作業者割当・既存テンプレートは削除しない。
-- 3工場共通の追加50項目・7分類。繰り返しても(category,label)の同一登録は増えない。
-- 無効化済みのテンプレートは勝手に再有効化しない。
-- 前提: sql/advanced/10_当日作業表_割当とテンプレート.sql が適用済み。
INSERT INTO daily_board_templates (category,label,active,created_by)
SELECT seed.category, seed.label, 1, 'SYSTEM'
FROM (
  SELECT 'SETUP' AS category, '型替え' AS label
  UNION ALL
  SELECT 'SETUP' AS category, '材料替え' AS label
  UNION ALL
  SELECT 'SETUP' AS category, '色替え' AS label
  UNION ALL
  SELECT 'SETUP' AS category, '段取り準備' AS label
  UNION ALL
  SELECT 'SETUP' AS category, '金型取り外し' AS label
  UNION ALL
  SELECT 'SETUP' AS category, '金型取り付け' AS label
  UNION ALL
  SELECT 'SETUP' AS category, '金型温度確認' AS label
  UNION ALL
  SELECT 'SETUP' AS category, '成形条件切替' AS label
  UNION ALL
  SELECT 'SETUP' AS category, '段取り後の試運転' AS label
  UNION ALL
  SELECT 'SETUP' AS category, '作業後の清掃' AS label
  UNION ALL
  SELECT 'QUALITY' AS category, '初品確認' AS label
  UNION ALL
  SELECT 'QUALITY' AS category, '外観確認' AS label
  UNION ALL
  SELECT 'QUALITY' AS category, '寸法測定' AS label
  UNION ALL
  SELECT 'QUALITY' AS category, '抜取検査' AS label
  UNION ALL
  SELECT 'QUALITY' AS category, '限度見本確認' AS label
  UNION ALL
  SELECT 'QUALITY' AS category, '検査記録記入' AS label
  UNION ALL
  SELECT 'QUALITY' AS category, '不良品隔離' AS label
  UNION ALL
  SELECT 'QUALITY' AS category, '良品・不良品の数量照合' AS label
  UNION ALL
  SELECT 'MATERIAL' AS category, '材料ロット確認' AS label
  UNION ALL
  SELECT 'MATERIAL' AS category, '材料投入' AS label
  UNION ALL
  SELECT 'MATERIAL' AS category, '材料補充' AS label
  UNION ALL
  SELECT 'MATERIAL' AS category, '材料乾燥条件確認' AS label
  UNION ALL
  SELECT 'MATERIAL' AS category, '材料残量確認' AS label
  UNION ALL
  SELECT 'MATERIAL' AS category, '材料切替前の残材回収' AS label
  UNION ALL
  SELECT 'EQUIPMENT' AS category, '始業点検' AS label
  UNION ALL
  SELECT 'EQUIPMENT' AS category, '設備異常確認' AS label
  UNION ALL
  SELECT 'EQUIPMENT' AS category, '成形機条件確認' AS label
  UNION ALL
  SELECT 'EQUIPMENT' AS category, '金型冷却水確認' AS label
  UNION ALL
  SELECT 'EQUIPMENT' AS category, '設備停止予定' AS label
  UNION ALL
  SELECT 'EQUIPMENT' AS category, '設備復旧確認' AS label
  UNION ALL
  SELECT 'EQUIPMENT' AS category, '設備清掃' AS label
  UNION ALL
  SELECT 'SAFETY' AS category, '保護具着用確認' AS label
  UNION ALL
  SELECT 'SAFETY' AS category, '安全カバー確認' AS label
  UNION ALL
  SELECT 'SAFETY' AS category, '危険箇所確認' AS label
  UNION ALL
  SELECT 'SAFETY' AS category, '異常時は作業停止' AS label
  UNION ALL
  SELECT 'SAFETY' AS category, '設備停止時の安全確認' AS label
  UNION ALL
  SELECT 'SAFETY' AS category, '通路・作業場所の整理' AS label
  UNION ALL
  SELECT 'NOTICE' AS category, '重点確認' AS label
  UNION ALL
  SELECT 'NOTICE' AS category, '作業条件変更あり' AS label
  UNION ALL
  SELECT 'NOTICE' AS category, '不良発生に注意' AS label
  UNION ALL
  SELECT 'NOTICE' AS category, '手配番号を確認' AS label
  UNION ALL
  SELECT 'NOTICE' AS category, '数量・納期を確認' AS label
  UNION ALL
  SELECT 'NOTICE' AS category, '金型損傷に注意' AS label
  UNION ALL
  SELECT 'NOTICE' AS category, '設備トラブル情報あり' AS label
  UNION ALL
  SELECT 'HANDOFF' AS category, '次シフトへ引継ぎ' AS label
  UNION ALL
  SELECT 'HANDOFF' AS category, '段取り進捗の引継ぎ' AS label
  UNION ALL
  SELECT 'HANDOFF' AS category, '材料残量の引継ぎ' AS label
  UNION ALL
  SELECT 'HANDOFF' AS category, '品質異常の引継ぎ' AS label
  UNION ALL
  SELECT 'HANDOFF' AS category, '設備状態の引継ぎ' AS label
  UNION ALL
  SELECT 'HANDOFF' AS category, '未完了作業の引継ぎ' AS label
) AS seed
WHERE NOT EXISTS (
  SELECT 1 FROM daily_board_templates t
  WHERE t.category=seed.category AND t.label=seed.label
);
