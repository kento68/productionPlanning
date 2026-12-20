-- ===============================================================
-- 【読み取り専用】生産計画・保存前の追加DB構造診断
-- 対象DBはphpMyAdminで選択する（または USE production_schedule_shiga;）。
-- 「不足」がある場合は非破壊更新SQLの適用を確認する。
-- データ変更を一切行わない。
-- ===============================================================
SELECT DATABASE() AS '現在のDB';

SELECT requested.table_name AS '確認テーブル',
       CASE WHEN t.table_name IS NULL THEN '不足' ELSE 'OK' END AS '状態'
FROM (
    SELECT 'production_plans' AS table_name UNION ALL
    SELECT 'plan_locks' UNION ALL
    SELECT 'production_actual_links' UNION ALL
    SELECT 'production_actuals' UNION ALL
    SELECT 'equipment_downtimes' UNION ALL
    SELECT 'machine_operating_hours' UNION ALL
    SELECT 'actual_sync_runs' UNION ALL
    SELECT 'planning_snapshots' UNION ALL
    SELECT 'daily_report_machine_map'
) requested
LEFT JOIN information_schema.tables t
    ON t.table_schema = DATABASE() AND t.table_name = requested.table_name
ORDER BY requested.table_name;

SELECT requested.column_name AS '計画の追加列',
       CASE WHEN c.column_name IS NULL THEN '不足' ELSE 'OK' END AS '状態'
FROM (
    SELECT 'work_type' AS column_name UNION ALL
    SELECT 'order_no' UNION ALL
    SELECT 'mold_code' UNION ALL
    SELECT 'parent_plan_id'
) requested
LEFT JOIN information_schema.columns c
    ON c.table_schema = DATABASE()
   AND c.table_name = 'production_plans'
   AND c.column_name = requested.column_name
ORDER BY requested.column_name;
