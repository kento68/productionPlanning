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
