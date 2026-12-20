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
