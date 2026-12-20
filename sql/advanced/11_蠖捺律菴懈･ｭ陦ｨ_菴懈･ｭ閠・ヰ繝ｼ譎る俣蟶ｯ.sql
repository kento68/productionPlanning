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
