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

-- ⑳：L/R側の手配個数を必要個数と独立して保存する。既存値は推測で埋めない。
DELIMITER //
DROP PROCEDURE IF EXISTS pp_lr_order_quantity_once//
CREATE PROCEDURE pp_lr_order_quantity_once()
BEGIN
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema=DATABASE()
                 AND table_name='plan_lr_sides' AND column_name='order_quantity') THEN
    ALTER TABLE plan_lr_sides ADD COLUMN order_quantity DECIMAL(18,6) NULL AFTER required_quantity;
  END IF;
END//
DELIMITER ;
CALL pp_lr_order_quantity_once();
DROP PROCEDURE pp_lr_order_quantity_once;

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
