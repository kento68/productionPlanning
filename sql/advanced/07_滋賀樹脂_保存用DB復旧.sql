-- ===============================================================
-- 【滋賀工場 樹脂】保存確定エラー：既存データを消さない追加SQL
-- 対象DB：production_schedule_shiga
-- 実行前にphpMyAdmin等で最新データを必ずバックアップしてください。
-- 計画・休日・品目・機械の既存データをDELETE/DROP/UPDATEしません。
-- 既存のSQLと重複しているテーブル・列・索引は原則追加をスキップします。
-- SQLはphpMyAdminでデータベースを選んでから実行できます。
-- ===============================================================
USE `production_schedule_shiga`;
SET NAMES utf8mb4;

-- ==================================================
-- 生産計画 × 電子日報 統合：既存データを消さないDDL
-- 対象: production_schedule_shiga / _shiga_rubber / _yamaguchi
-- 各DBへ「個別」に実行すること。MariaDB10.4 / MySQL8
-- 実行前に最新バックアップを取得すること。
-- ==================================================

-- ① 計画の照合キー。現行SQLには未定義。既存計画はNULLのまま維持する
-- work_typeは既存の付帯作業版に存在する場合も追加をスキップする
ALTER TABLE production_plans ADD COLUMN IF NOT EXISTS work_type VARCHAR(32) NOT NULL DEFAULT '生産';
-- 既存列があれば実行を省略する（MariaDB 10.4 のIF NOT EXISTS）。
ALTER TABLE production_plans ADD COLUMN IF NOT EXISTS order_no VARCHAR(100) NULL COMMENT '日報・手配番号';
ALTER TABLE production_plans ADD COLUMN IF NOT EXISTS mold_code VARCHAR(100) NULL COMMENT '金型識別子';
ALTER TABLE production_plans ADD COLUMN IF NOT EXISTS parent_plan_id BIGINT NULL COMMENT '分割元の計画ID';
CREATE INDEX IF NOT EXISTS idx_plan_order_machine ON production_plans(order_no,machine_code);
CREATE INDEX IF NOT EXISTS idx_plan_mold ON production_plans(mold_code,start_date);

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
ALTER TABLE production_actuals ADD COLUMN IF NOT EXISTS raw_machine_code VARCHAR(100) NULL;

