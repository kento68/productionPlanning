-- ==================================================
-- 計画DB: 移行後の構造・データを変えずに確認する
-- production_schedule_shiga 等、DBを選んで1個ずつ実行する
-- ==================================================
SELECT DATABASE() AS current_database;
SHOW COLUMNS FROM production_plans WHERE Field IN ('work_type','order_no','mold_code','parent_plan_id');
SHOW TABLES LIKE 'production_actuals';
SHOW TABLES LIKE 'production_actual_links';
SHOW TABLES LIKE 'plan_locks';
SHOW TABLES LIKE 'machine_operating_hours';
SHOW TABLES LIKE 'equipment_downtimes';
SHOW TABLES LIKE 'planning_snapshots';
SHOW TABLES LIKE 'daily_report_machine_map';
SELECT COUNT(*) AS existing_plans FROM production_plans WHERE deleted=0;
SELECT COUNT(*) AS imported_actuals FROM production_actuals;
SELECT COUNT(*) AS linked_actuals FROM production_actual_links;
SELECT COUNT(*) AS locked_plans FROM plan_locks;
