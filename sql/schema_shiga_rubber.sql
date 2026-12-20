-- 新規独立スキーマ専用。既存日報DB/user_masterのDDL・更新を含めない。
CREATE DATABASE IF NOT EXISTS production_schedule_shiga_rubber CHARACTER SET utf8mb4 COLLATE utf8mb4_bin;
USE production_schedule_shiga_rubber;

-- 設備コードとガント表示色。品目条件・計画から設備コードで参照する。
CREATE TABLE IF NOT EXISTS machines (
 id BIGINT PRIMARY KEY AUTO_INCREMENT, code VARCHAR(255) NOT NULL UNIQUE, label VARCHAR(255) NOT NULL, color VARCHAR(7) NOT NULL,
 version BIGINT NOT NULL DEFAULT 1, deleted BOOLEAN NOT NULL DEFAULT FALSE, updated_by VARCHAR(255) NOT NULL, updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
 source_key VARCHAR(255) UNIQUE, source_json LONGTEXT
) ENGINE=InnoDB;
-- 設備別の品目・成形条件。既存品番参照元はsource_key/source_jsonで追跡する。
CREATE TABLE IF NOT EXISTS item_masters (
 id BIGINT PRIMARY KEY AUTO_INCREMENT, machine_code VARCHAR(255) NOT NULL, display_name VARCHAR(255) NOT NULL, search_key VARCHAR(255) NOT NULL,
 cycle_seconds DECIMAL(18,6), cycle_note VARCHAR(255), cavities DECIMAL(18,6), takeout VARCHAR(255), posting VARCHAR(255), setup_hours DECIMAL(18,6),
 asplus_code VARCHAR(255), order_no VARCHAR(255), last_result_date DATE,
 version BIGINT NOT NULL DEFAULT 1, deleted BOOLEAN NOT NULL DEFAULT FALSE, updated_by VARCHAR(255) NOT NULL, updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
 source_key VARCHAR(255) UNIQUE, source_json LONGTEXT,
 FOREIGN KEY(machine_code) REFERENCES machines(code), INDEX(search_key), INDEX(asplus_code)
) ENGINE=InnoDB;
-- 材料名の正本。構成と在庫が同じ名称を参照する。
CREATE TABLE IF NOT EXISTS materials (
 id BIGINT PRIMARY KEY AUTO_INCREMENT, code VARCHAR(255) NOT NULL UNIQUE,
 version BIGINT NOT NULL DEFAULT 1, deleted BOOLEAN NOT NULL DEFAULT FALSE, updated_by VARCHAR(255) NOT NULL, updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
 source_key VARCHAR(255) UNIQUE, source_json LONGTEXT
) ENGINE=InnoDB;
-- 品目ごとの最大4材料。単量NULLは未設定であり0とは区別する。
CREATE TABLE IF NOT EXISTS item_materials (
 id BIGINT PRIMARY KEY AUTO_INCREMENT, item_id BIGINT NOT NULL, slot INT NOT NULL, material_code VARCHAR(255) NOT NULL, unit_grams DECIMAL(18,6),
 version BIGINT NOT NULL DEFAULT 1, deleted BOOLEAN NOT NULL DEFAULT FALSE, updated_by VARCHAR(255) NOT NULL, updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
 source_key VARCHAR(255) UNIQUE, source_json LONGTEXT,
 FOREIGN KEY(item_id) REFERENCES item_masters(id), FOREIGN KEY(material_code) REFERENCES materials(code), UNIQUE(item_id,slot), CHECK(slot BETWEEN 1 AND 4)
) ENGINE=InnoDB;
-- 取得時点ごとの在庫履歴。過去在庫を上書きせず最新取得日時を集計で選ぶ。
CREATE TABLE IF NOT EXISTS material_stocks (
 id BIGINT PRIMARY KEY AUTO_INCREMENT, material_code VARCHAR(255) NOT NULL, quantity_kg DECIMAL(18,6) NOT NULL, observed_at DATETIME NOT NULL, origin VARCHAR(255) NOT NULL,
 version BIGINT NOT NULL DEFAULT 1, deleted BOOLEAN NOT NULL DEFAULT FALSE, updated_by VARCHAR(255) NOT NULL, updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
 source_key VARCHAR(255) UNIQUE, source_json LONGTEXT, FOREIGN KEY(material_code) REFERENCES materials(code), INDEX(material_code,observed_at)
) ENGINE=InnoDB;
-- 計画の入力値と計算値を保存。手動工数・手動終了日時は別列で保持する。
CREATE TABLE IF NOT EXISTS production_plans (
 id BIGINT PRIMARY KEY AUTO_INCREMENT, display_order BIGINT NOT NULL, remarks VARCHAR(255), order_quantity DECIMAL(18,6), due_date DATE,
 machine_code VARCHAR(255) NOT NULL, item_id BIGINT, factory_part_id BIGINT, display_name VARCHAR(255) NOT NULL, work_type VARCHAR(40) NOT NULL DEFAULT '生産', cycle_seconds DECIMAL(18,6), cavities DECIMAL(18,6), required_quantity DECIMAL(18,6),
 calculated_hours DECIMAL(18,6), manual_hours DECIMAL(18,6), status VARCHAR(255), start_date DATE, calculated_end_date DATE, manual_end_date DATE,
 start_time TIME, calculated_end_time TIME, manual_end_time TIME,
 version BIGINT NOT NULL DEFAULT 1, deleted BOOLEAN NOT NULL DEFAULT FALSE, updated_by VARCHAR(255) NOT NULL, updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
 source_key VARCHAR(255) UNIQUE, source_json LONGTEXT,
 FOREIGN KEY(machine_code) REFERENCES machines(code), FOREIGN KEY(item_id) REFERENCES item_masters(id), INDEX(display_order), INDEX(status,start_date), INDEX(machine_code,start_date)
) ENGINE=InnoDB;
-- 同日の重複を現行互換計算で識別するため、休日の日付には一意制約を付けない。
CREATE TABLE IF NOT EXISTS factory_holidays (
 id BIGINT PRIMARY KEY AUTO_INCREMENT, holiday_date DATE NOT NULL, label VARCHAR(255),
 version BIGINT NOT NULL DEFAULT 1, deleted BOOLEAN NOT NULL DEFAULT FALSE, updated_by VARCHAR(255) NOT NULL, updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
 source_key VARCHAR(255) UNIQUE, source_json LONGTEXT, INDEX(holiday_date)
) ENGINE=InnoDB;
-- 新規アプリ内の業務設定。既存DBの設定や接続資格情報は保存しない。
CREATE TABLE IF NOT EXISTS app_settings (
 id BIGINT PRIMARY KEY AUTO_INCREMENT, setting_key VARCHAR(255) NOT NULL UNIQUE, setting_value VARCHAR(255),
 version BIGINT NOT NULL DEFAULT 1, deleted BOOLEAN NOT NULL DEFAULT FALSE, updated_by VARCHAR(255) NOT NULL, updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
 source_key VARCHAR(255) UNIQUE, source_json LONGTEXT
) ENGINE=InnoDB;
-- ファイルハッシュと種別で同一取込を識別し、二重確定を防ぐ。
CREATE TABLE IF NOT EXISTS import_jobs (
 id BIGINT PRIMARY KEY AUTO_INCREMENT, file_hash CHAR(64) NOT NULL, kind VARCHAR(40) NOT NULL, file_name VARCHAR(255) NOT NULL,
 state VARCHAR(20) NOT NULL DEFAULT 'PREVIEW', actor VARCHAR(255) NOT NULL, created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP, committed_at DATETIME,
 UNIQUE(file_hash,kind)
) ENGINE=InnoDB;
-- 取込候補・変更前の版・原文を保存。エラー行がある場合は確定を保留する。
CREATE TABLE IF NOT EXISTS import_job_rows (
 id BIGINT PRIMARY KEY AUTO_INCREMENT, job_id BIGINT NOT NULL, row_no INT NOT NULL, entity_name VARCHAR(60) NOT NULL,
 source_key VARCHAR(255) NOT NULL, target_id BIGINT, target_version BIGINT, data_json LONGTEXT NOT NULL, original_json LONGTEXT, before_json LONGTEXT,
 message TEXT, has_error BOOLEAN NOT NULL DEFAULT FALSE, FOREIGN KEY(job_id) REFERENCES import_jobs(id), INDEX(job_id,row_no)
) ENGINE=InnoDB;
-- 操作主体・対象・変更内容を追跡。業務データと同じトランザクションで記録する。
CREATE TABLE IF NOT EXISTS audit_logs (
 id BIGINT PRIMARY KEY AUTO_INCREMENT, actor VARCHAR(255) NOT NULL, entity_name VARCHAR(60) NOT NULL, entity_id BIGINT NOT NULL,
 action VARCHAR(40) NOT NULL, detail_json LONGTEXT NOT NULL, created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP, INDEX(created_at)
) ENGINE=InnoDB;


-- BEGIN PRODUCTION_PLANNING_LATEST
-- 新規環境用。以下の拡張定義は既存行を削除せず、再実行時も重複登録を防ぐ。

-- 追加定義: sql\advanced\01_plan_actual.sql
-- ==================================================
-- 生産計画 × 電子日報 統合：既存データを消さないDDL
-- 対象: production_schedule_shiga / _shiga_rubber / _yamaguchi
-- 各DBへ「個別」に実行すること。MariaDB10.4 / MySQL8
-- 実行前に最新バックアップを取得すること。
-- ==================================================

-- ① 計画の照合キー。MariaDBとMySQL 8の両方で再実行できるよう、列・索引の有無を調べる。
-- 既存計画の手配番号はNULLのままとし、日報と品番による推測照合はしない。
DELIMITER //
DROP PROCEDURE IF EXISTS pp_actual_plan_columns_once//
CREATE PROCEDURE pp_actual_plan_columns_once()
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema=DATABASE()
        AND table_name='production_plans' AND column_name='work_type') THEN
        ALTER TABLE production_plans ADD COLUMN work_type VARCHAR(32) NOT NULL DEFAULT '生産';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema=DATABASE()
        AND table_name='production_plans' AND column_name='order_no') THEN
        ALTER TABLE production_plans ADD COLUMN order_no VARCHAR(100) NULL COMMENT '日報・手配番号';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema=DATABASE()
        AND table_name='production_plans' AND column_name='mold_code') THEN
        ALTER TABLE production_plans ADD COLUMN mold_code VARCHAR(100) NULL COMMENT '金型識別子';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema=DATABASE()
        AND table_name='production_plans' AND column_name='parent_plan_id') THEN
        ALTER TABLE production_plans ADD COLUMN parent_plan_id BIGINT NULL COMMENT '分割元の計画ID';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM information_schema.statistics WHERE table_schema=DATABASE()
        AND table_name='production_plans' AND index_name='idx_plan_order_machine') THEN
        CREATE INDEX idx_plan_order_machine ON production_plans(order_no,machine_code);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM information_schema.statistics WHERE table_schema=DATABASE()
        AND table_name='production_plans' AND index_name='idx_plan_mold') THEN
        CREATE INDEX idx_plan_mold ON production_plans(mold_code,start_date);
    END IF;
END//
DELIMITER ;
CALL pp_actual_plan_columns_once();
DROP PROCEDURE pp_actual_plan_columns_once;

-- ② 固定計画は同じIDの編集/削除/繰り下げを禁止する
CREATE TABLE IF NOT EXISTS plan_locks (
    plan_id BIGINT NOT NULL PRIMARY KEY,
    reason VARCHAR(255) NULL,
    locked_by VARCHAR(100) NOT NULL,
    locked_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ③ 設備・曜日別の稼働時間。ルール未登録時は従来計算を維持
CREATE TABLE IF NOT EXISTS machine_operating_hours (
    id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    machine_code VARCHAR(255) NOT NULL,
    weekday TINYINT NOT NULL COMMENT '1:月曜～7:日曜',
    start_time TIME NOT NULL,
    end_time TIME NOT NULL,
    enabled TINYINT(1) NOT NULL DEFAULT 1,
    UNIQUE KEY uq_machine_day_window(machine_code,weekday,start_time,end_time),
    INDEX idx_machine_day(machine_code,weekday)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ④ 設備停止。ダウンタイムは生産計画と別テーブルで管理
CREATE TABLE IF NOT EXISTS equipment_downtimes (
    id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    machine_code VARCHAR(255) NOT NULL,
    start_at DATETIME NOT NULL,
    end_at DATETIME NOT NULL,
    reason VARCHAR(255) NOT NULL,
    entered_by VARCHAR(100) NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    INDEX idx_downtime_machine(machine_code,start_at,end_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ⑤ 電子日報の実績スナップショット。元DBは一切UPDATEしない
CREATE TABLE IF NOT EXISTS production_actuals (
    id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    source_system VARCHAR(80) NOT NULL,
    source_record_id VARCHAR(180) NOT NULL,
    source_line VARCHAR(40) NOT NULL DEFAULT '',
    actual_date DATE NOT NULL,
    machine_code VARCHAR(100) NOT NULL,
    order_no VARCHAR(100) NULL,
    part_code VARCHAR(150) NULL,
    good_qty DECIMAL(18,6) NOT NULL DEFAULT 0,
    defect_qty DECIMAL(18,6) NOT NULL DEFAULT 0,
    work_hours DECIMAL(18,6) NULL,
    source_updated_at DATETIME NULL,
    imported_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UNIQUE KEY uq_source_record(source_system,source_record_id,source_line),
    INDEX idx_actual_order_machine(order_no,machine_code),
    INDEX idx_actual_date(actual_date)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ⑥ 誤照合を防ぐため、計画と実績の紐づけを明示的に保存する
CREATE TABLE IF NOT EXISTS production_actual_links (
    actual_id BIGINT NOT NULL PRIMARY KEY,
    plan_id BIGINT NOT NULL,
    link_method VARCHAR(20) NOT NULL COMMENT 'AUTO/MANUAL',
    linked_by VARCHAR(100) NOT NULL,
    linked_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    INDEX idx_link_plan(plan_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ⑦ 実績同期の実行履歴
CREATE TABLE IF NOT EXISTS actual_sync_runs (
    id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    started_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    finished_at DATETIME NULL,
    imported_count INT NOT NULL DEFAULT 0,
    linked_count INT NOT NULL DEFAULT 0,
    unmatched_count INT NOT NULL DEFAULT 0,
    status VARCHAR(24) NOT NULL DEFAULT 'RUNNING',
    message VARCHAR(255) NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ⑧ 計画の世代スナップショットとシミュレーション
CREATE TABLE IF NOT EXISTS planning_snapshots (
    id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    title VARCHAR(120) NOT NULL,
    snapshot_type VARCHAR(20) NOT NULL DEFAULT 'BASELINE',
    contents_json LONGTEXT NOT NULL,
    created_by VARCHAR(100) NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ⑨ 電子日報の設備No.表記と工程表コードの差異を明示的に補正
CREATE TABLE IF NOT EXISTS daily_report_machine_map (
    source_system VARCHAR(80) NOT NULL,
    source_machine_code VARCHAR(100) NOT NULL,
    plan_machine_code VARCHAR(100) NOT NULL,
    PRIMARY KEY(source_system,source_machine_code)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
DELIMITER //
DROP PROCEDURE IF EXISTS pp_actual_machine_column_once//
CREATE PROCEDURE pp_actual_machine_column_once()
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema=DATABASE()
        AND table_name='production_actuals' AND column_name='raw_machine_code') THEN
        ALTER TABLE production_actuals ADD COLUMN raw_machine_code VARCHAR(100) NULL;
    END IF;
END//
DELIMITER ;
CALL pp_actual_machine_column_once();
DROP PROCEDURE pp_actual_machine_column_once;

-- 追加定義: sql\advanced\08_decision_features.sql
-- productionPlanning 2026-11-21: 意思決定補助機能の追加（既存計画・日報を変更しない）。
-- 実行する計画DB（例：production_schedule_shiga）を選択後に実行する。
-- 代替設備は管理者が明示的に適合を登録した設備のみ候補とする。
CREATE TABLE IF NOT EXISTS planning_machine_eligibility (
 id BIGINT PRIMARY KEY AUTO_INCREMENT,
 item_id BIGINT NOT NULL,
 machine_code VARCHAR(255) NOT NULL,
 verified_cycle_seconds DECIMAL(18,6) NOT NULL,
 verified_cavities DECIMAL(18,6) NOT NULL,
 verified_by VARCHAR(255) NOT NULL,
 verified_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
 UNIQUE KEY uq_eligibility (item_id,machine_code),
 INDEX idx_eligible_machine(machine_code)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 段取り条件は成形日報の品番から推定しない。工程表側の確認済み入力だけを使用する。
CREATE TABLE IF NOT EXISTS planning_setup_attributes (
 plan_id BIGINT PRIMARY KEY,
 material_code VARCHAR(100) NULL,
 color_code VARCHAR(100) NULL,
 updated_by VARCHAR(255) NOT NULL,
 updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 異なる材料・色・金型への切替に要する時間。未登録は推定計算の対象外。
CREATE TABLE IF NOT EXISTS planning_setup_standards (
 attribute_name VARCHAR(32) PRIMARY KEY,
 change_minutes INT NOT NULL,
 updated_by VARCHAR(255) NOT NULL,
 updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 本番計画とは独立した複数案を保持。案の確定は既存の保存前プレビューで処理する。
CREATE TABLE IF NOT EXISTS planning_scenarios (
 id BIGINT PRIMARY KEY AUTO_INCREMENT,
 name VARCHAR(120) NOT NULL,
 baseline_json LONGTEXT NOT NULL,
 draft_json LONGTEXT NOT NULL,
 version BIGINT NOT NULL DEFAULT 1,
 created_by VARCHAR(255) NOT NULL,
 created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
 updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
 INDEX idx_scenario_recent(updated_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 当日分のみを表示する引継ぎメモ。実績や計画を変更しない。
CREATE TABLE IF NOT EXISTS planning_handoff_notes (
 id BIGINT PRIMARY KEY AUTO_INCREMENT,
 target_date DATE NOT NULL,
 machine_code VARCHAR(255) NOT NULL,
 plan_id BIGINT NULL,
 shift_name VARCHAR(30) NOT NULL,
 content VARCHAR(800) NOT NULL,
 resolved TINYINT(1) NOT NULL DEFAULT 0,
 entered_by VARCHAR(255) NOT NULL,
 created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
 updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
 INDEX idx_handoff_today(target_date,resolved),
 INDEX idx_handoff_plan(plan_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 追加定義: sql\advanced\09_holiday_work.sql
-- 休日中の運転モードを計画に明示保存する。滋賀樹脂・滋賀ゴム・山口の計画DBごとに実行。
-- 既存の生産計画・休日マスタ・日報DBは削除・変更しない。実行前にバックアップを取得する。
-- MySQL 8 / MariaDB 共通の information_schema 判定で二重追加を避ける。
SET @column_exists = (SELECT COUNT(*) FROM information_schema.COLUMNS
  WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'production_plans' AND COLUMN_NAME = 'holiday_operation');
SET @migration = IF(@column_exists = 0,
  'ALTER TABLE `production_plans` ADD COLUMN `holiday_operation` VARCHAR(16) NOT NULL DEFAULT ''STOP'' COMMENT ''STOP=休日停止、CONTINUOUS=管理者許可による連続運転''',
  'SELECT ''holiday_operation: already exists'' AS message');
PREPARE holiday_migration FROM @migration;
EXECUTE holiday_migration;
DEALLOCATE PREPARE holiday_migration;

-- 追加定義: sql\advanced\10_当日作業表_割当とテンプレート.sql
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

-- 追加定義: sql\advanced\11_当日作業表_作業者バー時間帯.sql
-- 2026-11-22 当日作業表：作業者バーの時間帯・表示段（工場別の計画DBに実行）
-- 前提: sql/advanced/10_当日作業表_割当とテンプレート.sql が適用済み。
-- 既存の計画・割当・日報を変更しない。繰返し実行してもテーブルを重複作成しない。
CREATE TABLE IF NOT EXISTS daily_board_worker_bars (
  entry_id BIGINT NOT NULL PRIMARY KEY,
  start_minute SMALLINT UNSIGNED NOT NULL,
  end_minute SMALLINT UNSIGNED NOT NULL,
  lane_no SMALLINT UNSIGNED NOT NULL DEFAULT 0,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  CONSTRAINT fk_daily_board_worker_entry FOREIGN KEY (entry_id)
    REFERENCES daily_board_entries(id) ON DELETE CASCADE,
  CONSTRAINT chk_daily_board_worker_times CHECK
    (start_minute < end_minute AND end_minute <= 1440),
  CONSTRAINT chk_daily_board_worker_lane CHECK (lane_no <= 12)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 初回追加後: SHOW TABLES LIKE 'daily_board_worker_bars';
-- 各工場の計画DB (滋賀樹脂/滋賀ゴム/山口) で必要に応じて実行する。

-- 追加定義: sql\advanced\11_作業表_分類別テンプレート追加.sql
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

-- 追加定義: sql\advanced\12_作業注意テンプレート分類追加_20261123.sql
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

-- 追加定義: sql\advanced\13_planning_features.sql
-- 工場別の計画DBを選択して実行する。共通ﾏｽﾀDBと電子日報DBには適用しない。
-- 既存行を更新・削除せず、今回の表示・稼働条件に必要な保存先だけを追加する。
CREATE TABLE IF NOT EXISTS planning_groups (
  id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  group_name VARCHAR(120) NOT NULL,
  due_date DATE NULL,
  remarks VARCHAR(255) NULL,
  left_color CHAR(7) NULL,
  bar_color CHAR(7) NULL,
  version BIGINT NOT NULL DEFAULT 1,
  deleted TINYINT(1) NOT NULL DEFAULT 0,
  updated_by VARCHAR(100) NOT NULL,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  INDEX idx_planning_groups_name (deleted,group_name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 品目のL・R対応は既存の品名・ｻｲｸﾙ・取り数を複製せず、組合せだけを保持する。
CREATE TABLE IF NOT EXISTS item_lr_pairs (
  id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  left_item_id BIGINT NOT NULL,
  right_item_id BIGINT NOT NULL,
  standard_mode VARCHAR(20) NOT NULL DEFAULT 'SAME_MACHINE',
  version BIGINT NOT NULL DEFAULT 1,
  deleted TINYINT(1) NOT NULL DEFAULT 0,
  updated_by VARCHAR(100) NOT NULL,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  active_left_id BIGINT GENERATED ALWAYS AS (IF(deleted=0,left_item_id,NULL)) STORED,
  active_right_id BIGINT GENERATED ALWAYS AS (IF(deleted=0,right_item_id,NULL)) STORED,
  UNIQUE KEY uq_item_lr_left (active_left_id),
  UNIQUE KEY uq_item_lr_right (active_right_id),
  -- 外部のfactory_part_masterを参照するID。別DBなのでFKを作らず、Servletで工場・区分を照合する。
  CONSTRAINT chk_item_lr_distinct CHECK (left_item_id<>right_item_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 先行版で誤って計画DB内の旧品目表へ付けたFKを除去する。
-- L/Rの品目IDは共通ﾏｽﾀDBのparts.idであり、同一DB内のitem_masters.idではない。
-- 組合せ行は変更しない。FKが存在しない新規環境でも再実行できる。
DELIMITER //
DROP PROCEDURE IF EXISTS pp_drop_legacy_lr_fk//
CREATE PROCEDURE pp_drop_legacy_lr_fk()
BEGIN
  IF EXISTS (SELECT 1 FROM information_schema.table_constraints
             WHERE table_schema=DATABASE() AND table_name='item_lr_pairs'
               AND constraint_name='fk_item_lr_left' AND constraint_type='FOREIGN KEY') THEN
    ALTER TABLE item_lr_pairs DROP FOREIGN KEY fk_item_lr_left;
  END IF;
  IF EXISTS (SELECT 1 FROM information_schema.table_constraints
             WHERE table_schema=DATABASE() AND table_name='item_lr_pairs'
               AND constraint_name='fk_item_lr_right' AND constraint_type='FOREIGN KEY') THEN
    ALTER TABLE item_lr_pairs DROP FOREIGN KEY fk_item_lr_right;
  END IF;
END//
DELIMITER ;
CALL pp_drop_legacy_lr_fk();
DROP PROCEDURE pp_drop_legacy_lr_fk;

-- 同一設備では1本の計画ﾊﾞｰにL・Rの手配番号と数量を別々に紐付ける。
-- 異なる設備では各計画を個別に保持し、同じset_idで案件として扱う。
CREATE TABLE IF NOT EXISTS plan_lr_sets (
  id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  mode VARCHAR(20) NOT NULL,
  group_id BIGINT NULL,
  version BIGINT NOT NULL DEFAULT 1,
  deleted TINYINT(1) NOT NULL DEFAULT 0,
  updated_by VARCHAR(100) NOT NULL,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  INDEX idx_plan_lr_sets_group (group_id),
  CONSTRAINT chk_plan_lr_mode CHECK (mode IN ('SAME_MACHINE','SEPARATE_MACHINE'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS plan_lr_sides (
  id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  set_id BIGINT NOT NULL,
  plan_id BIGINT NOT NULL,
  side CHAR(1) NOT NULL,
  item_id BIGINT NULL,
  order_no VARCHAR(100) NULL,
  required_quantity DECIMAL(18,6) NULL,
  order_quantity DECIMAL(18,6) NULL,
  cavities DECIMAL(18,6) NULL,
  due_date DATE NULL,
  UNIQUE KEY uq_plan_lr_side (set_id,side),
  INDEX idx_plan_lr_side_plan (plan_id),
  INDEX idx_plan_lr_side_order (order_no),
  CONSTRAINT fk_plan_lr_side_set FOREIGN KEY (set_id) REFERENCES plan_lr_sets(id),
  CONSTRAINT fk_plan_lr_side_plan FOREIGN KEY (plan_id) REFERENCES production_plans(id),
  CONSTRAINT chk_plan_lr_side CHECK (side IN ('L','R'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 非稼働枠は工場・設備・計画の優先順位を持つ。1日に複数の枠を設定できる。
CREATE TABLE IF NOT EXISTS planning_nonworking_windows (
  id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  scope_type VARCHAR(10) NOT NULL,
  machine_code VARCHAR(255) NULL,
  plan_id BIGINT NULL,
  weekday_no TINYINT NOT NULL,
  start_time TIME NOT NULL,
  end_time TIME NOT NULL,
  version BIGINT NOT NULL DEFAULT 1,
  deleted TINYINT(1) NOT NULL DEFAULT 0,
  updated_by VARCHAR(100) NOT NULL,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  INDEX idx_nonworking_scope (scope_type,machine_code,plan_id,weekday_no,deleted),
  CONSTRAINT chk_nonworking_scope CHECK (scope_type IN ('FACTORY','MACHINE','PLAN')),
  CONSTRAINT chk_nonworking_weekday CHECK (weekday_no BETWEEN 1 AND 7),
  CONSTRAINT chk_nonworking_time CHECK (start_time<>end_time)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 日別調整は標準稼働時間を変更しない。対象日と調整時間を別に保存する。
CREATE TABLE IF NOT EXISTS planning_daily_overrides (
  id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  plan_id BIGINT NOT NULL,
  work_date DATE NOT NULL,
  work_minutes INT NOT NULL,
  version BIGINT NOT NULL DEFAULT 1,
  updated_by VARCHAR(100) NOT NULL,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  UNIQUE KEY uq_daily_override (plan_id,work_date),
  CONSTRAINT fk_daily_override_plan FOREIGN KEY (plan_id) REFERENCES production_plans(id),
  CONSTRAINT chk_daily_override_minutes CHECK (work_minutes BETWEEN 0 AND 1440)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- MySQL 8.1でも再実行できるよう、既存ｶﾗﾑの有無を検査してから追加する。
DELIMITER //
DROP PROCEDURE IF EXISTS pp_add_column_once//
CREATE PROCEDURE pp_add_column_once(IN p_table_name VARCHAR(64), IN p_column_name VARCHAR(64), IN p_column_sql VARCHAR(255))
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema=DATABASE() AND table_name=p_table_name AND column_name=p_column_name
  ) THEN
    SET @pp_sql=CONCAT('ALTER TABLE `',p_table_name,'` ADD COLUMN `',p_column_name,'` ',p_column_sql);
    PREPARE pp_stmt FROM @pp_sql;
    EXECUTE pp_stmt;
    DEALLOCATE PREPARE pp_stmt;
  END IF;
END//
DELIMITER ;
CALL pp_add_column_once('production_plans','group_id','BIGINT NULL');
CALL pp_add_column_once('production_plans','left_color','CHAR(7) NULL');
CALL pp_add_column_once('production_plans','bar_color','CHAR(7) NULL');
CALL pp_add_column_once('production_plans','lr_set_id','BIGINT NULL');
-- 既存の作業表割当は0:00起点として維持。新規割当だけ8:30起点で保存する。
CALL pp_add_column_once('daily_board_entries','time_basis','VARCHAR(10) NOT NULL DEFAULT ''CALENDAR''');
DROP PROCEDURE pp_add_column_once;

-- 所属案件による一覧・一括移動で全計画走査を避ける。
DELIMITER //
DROP PROCEDURE IF EXISTS pp_add_group_index_once//
CREATE PROCEDURE pp_add_group_index_once()
BEGIN
  IF NOT EXISTS (SELECT 1 FROM information_schema.statistics
                 WHERE table_schema=DATABASE() AND table_name='production_plans'
                   AND index_name='idx_production_plans_group') THEN
    ALTER TABLE production_plans ADD INDEX idx_production_plans_group(group_id,deleted);
  END IF;
END//
DELIMITER ;
CALL pp_add_group_index_once();
DROP PROCEDURE pp_add_group_index_once;
-- END PRODUCTION_PLANNING_LATEST
-- ⑰・⑲・㉒：既存の休日や計画を削除せず、日別例外と部分停止を追加する。
CREATE TABLE IF NOT EXISTS factory_calendar_exceptions (
  id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  work_date DATE NOT NULL,
  day_type VARCHAR(10) NOT NULL,
  reason VARCHAR(255) NULL,
  version BIGINT NOT NULL DEFAULT 1,
  deleted TINYINT(1) NOT NULL DEFAULT 0,
  updated_by VARCHAR(100) NOT NULL,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  UNIQUE KEY uq_calendar_exception_date (work_date),
  CONSTRAINT chk_calendar_exception_type CHECK (day_type IN ('HOLIDAY','WORKDAY'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 勤務帯の時刻は登録時にstart_at/end_atへ固定し、後の標準勤務帯変更では書き換えない。
CREATE TABLE IF NOT EXISTS factory_calendar_stops (
  id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  work_date DATE NOT NULL,
  stop_type VARCHAR(12) NOT NULL,
  start_at DATETIME NOT NULL,
  end_at DATETIME NOT NULL,
  reason VARCHAR(255) NULL,
  version BIGINT NOT NULL DEFAULT 1,
  deleted TINYINT(1) NOT NULL DEFAULT 0,
  updated_by VARCHAR(100) NOT NULL,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  INDEX idx_calendar_stop_period (start_at,end_at,deleted),
  INDEX idx_calendar_stop_day (work_date,deleted),
  CONSTRAINT chk_calendar_stop_type CHECK (stop_type IN ('DAY','NIGHT','CUSTOM')),
  CONSTRAINT chk_calendar_stop_interval CHECK (end_at>start_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
