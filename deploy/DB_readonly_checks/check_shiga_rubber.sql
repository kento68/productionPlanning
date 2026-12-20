-- 【読み取り専用】shiga_rubber：この工場用DBの必要なテーブルを確認する。
-- 結果に「不足」がある場合、移行SQLを検証環境で個別に調べてください。
SELECT required_table.table_name AS 必要テーブル,
       CASE WHEN installed.TABLE_NAME IS NULL THEN '不足' ELSE 'OK' END AS 確認結果
FROM (
  SELECT 'app_settings' AS table_name
  UNION ALL SELECT 'audit_logs'
  UNION ALL SELECT 'factory_holidays'
  UNION ALL SELECT 'import_jobs'
  UNION ALL SELECT 'import_job_rows'
  UNION ALL SELECT 'item_masters'
  UNION ALL SELECT 'item_materials'
  UNION ALL SELECT 'machines'
  UNION ALL SELECT 'materials'
  UNION ALL SELECT 'material_stocks'
  UNION ALL SELECT 'production_plans'
  UNION ALL SELECT 'plan_locks'
  UNION ALL SELECT 'production_actual_links'
  UNION ALL SELECT 'production_actuals'
  UNION ALL SELECT 'machine_operating_hours'
  UNION ALL SELECT 'equipment_downtimes'
  UNION ALL SELECT 'actual_sync_runs'
  UNION ALL SELECT 'planning_snapshots'
  UNION ALL SELECT 'daily_report_machine_map'
  UNION ALL SELECT 'daily_board_entries'
  UNION ALL SELECT 'daily_board_worker_bars'
  UNION ALL SELECT 'daily_board_templates'
) AS required_table
LEFT JOIN information_schema.TABLES AS installed
  ON installed.TABLE_SCHEMA = 'production_schedule_shiga_rubber'
 AND installed.TABLE_NAME = required_table.table_name
ORDER BY required_table.table_name;

-- 重要列の存在を確認。実装の稼働には各工場とも同じ列が必要。
SELECT COLUMN_NAME, DATA_TYPE
FROM information_schema.COLUMNS
WHERE TABLE_SCHEMA='production_schedule_shiga_rubber' AND TABLE_NAME='production_plans'
AND COLUMN_NAME IN ('machine_code','work_type','order_no','mold_code','parent_plan_id',
  'start_date','start_time','manual_end_date','manual_end_time',
  'calculated_end_date','calculated_end_time','holiday_operation','version','deleted')
ORDER BY COLUMN_NAME;
