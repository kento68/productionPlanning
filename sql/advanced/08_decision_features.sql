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
