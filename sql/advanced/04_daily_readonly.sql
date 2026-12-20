-- ==================================================
-- 日報DB dailymoldingwork の事前確認（元データを変更しない）
-- ※ 承認フラグ flag の意味はアプリ担当者に必ず確認すること
-- ==================================================
USE dailymoldingwork;
SELECT COUNT(*) AS report_rows FROM products;
SELECT flag,COUNT(*) AS row_count FROM products GROUP BY flag ORDER BY flag;
SELECT machinecode, COUNT(*) AS row_count FROM products GROUP BY machinecode ORDER BY row_count DESC LIMIT 50;
SELECT id,workperformancedate,arrangementnumber,machinecode,partnumber,numbernodefectiveproducts,totalnumberdefects,machinetime,workmantime
  FROM products ORDER BY id DESC LIMIT 20;
-- 以下は VIEW 02 の適用後に実行
SELECT source_system,source_record_id,source_line,actual_date,machine_code,order_no,part_code,good_qty,defect_qty,work_hours
  FROM production_planning_actuals_v1 ORDER BY actual_date DESC LIMIT 20;
