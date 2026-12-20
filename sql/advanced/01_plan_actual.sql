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
