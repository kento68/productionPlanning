-- 共通品目の選択元を追跡する任意列。既存item_idと保存済み計画は保持します。
USE production_schedule_shiga;
SET @ddl = IF((SELECT COUNT(*) FROM information_schema.columns WHERE table_schema=DATABASE() AND table_name='production_plans' AND column_name='factory_part_id')=0, 'ALTER TABLE production_plans ADD COLUMN factory_part_id BIGINT NULL AFTER item_id', 'SELECT 1');
PREPARE add_part_reference FROM @ddl;
EXECUTE add_part_reference;
DEALLOCATE PREPARE add_part_reference;
USE production_schedule_shiga_rubber;
SET @ddl = IF((SELECT COUNT(*) FROM information_schema.columns WHERE table_schema=DATABASE() AND table_name='production_plans' AND column_name='factory_part_id')=0, 'ALTER TABLE production_plans ADD COLUMN factory_part_id BIGINT NULL AFTER item_id', 'SELECT 1');
PREPARE add_part_reference FROM @ddl;
EXECUTE add_part_reference;
DEALLOCATE PREPARE add_part_reference;
USE production_schedule_yamaguchi;
SET @ddl = IF((SELECT COUNT(*) FROM information_schema.columns WHERE table_schema=DATABASE() AND table_name='production_plans' AND column_name='factory_part_id')=0, 'ALTER TABLE production_plans ADD COLUMN factory_part_id BIGINT NULL AFTER item_id', 'SELECT 1');
PREPARE add_part_reference FROM @ddl;
EXECUTE add_part_reference;
DEALLOCATE PREPARE add_part_reference;
