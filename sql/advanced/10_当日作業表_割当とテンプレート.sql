-- 当日作業表の追加テーブル。使用中の工場別「計画DB」を選択して実行する。
-- production_plans / machines / 日報DB は変更しない。3工場で使用するなら各計画DBへ同じSQLを適用する。
-- 日付・計画ID・設備は毎回production_plansから参照するため、設備や計画日時を二重保存しない。
CREATE TABLE IF NOT EXISTS daily_board_templates (
  id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  category VARCHAR(16) NOT NULL,
  label VARCHAR(120) NOT NULL,
  active TINYINT(1) NOT NULL DEFAULT 1,
  created_by VARCHAR(100) NOT NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  INDEX idx_daily_template_active (active,category)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS daily_board_entries (
  id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  plan_id BIGINT NOT NULL,
  work_date DATE NOT NULL,
  category VARCHAR(16) NOT NULL,
  label VARCHAR(120) NOT NULL,
  reference_id VARCHAR(100) NOT NULL DEFAULT '',
  version BIGINT NOT NULL DEFAULT 1,
  created_by VARCHAR(100) NOT NULL,
  updated_by VARCHAR(100) NOT NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  INDEX idx_daily_entries_date (work_date,plan_id),
  INDEX idx_daily_entries_plan (plan_id,work_date)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 初期テンプレート。WHERE NOT EXISTSにより繰返し実行しても二重登録しない。
INSERT INTO daily_board_templates (category,label,created_by)
SELECT 'SETUP','型替え','SYSTEM' WHERE NOT EXISTS
(SELECT 1 FROM daily_board_templates WHERE category='SETUP' AND label='型替え');
INSERT INTO daily_board_templates (category,label,created_by)
SELECT 'SETUP','色替え','SYSTEM' WHERE NOT EXISTS
(SELECT 1 FROM daily_board_templates WHERE category='SETUP' AND label='色替え');
INSERT INTO daily_board_templates (category,label,created_by)
SELECT 'QUALITY','初品確認','SYSTEM' WHERE NOT EXISTS
(SELECT 1 FROM daily_board_templates WHERE category='QUALITY' AND label='初品確認');
INSERT INTO daily_board_templates (category,label,created_by)
SELECT 'NOTICE','重点確認','SYSTEM' WHERE NOT EXISTS
(SELECT 1 FROM daily_board_templates WHERE category='NOTICE' AND label='重点確認');
INSERT INTO daily_board_templates (category,label,created_by)
SELECT 'HANDOFF','次シフトへ引継ぎ','SYSTEM' WHERE NOT EXISTS
(SELECT 1 FROM daily_board_templates WHERE category='HANDOFF' AND label='次シフトへ引継ぎ');

-- 標準テンプレートの分類追加（再実行しても重複なし）。
-- 続けて同じフォルダの 12_作業注意テンプレート分類追加_20261123.sql を適用してください。
