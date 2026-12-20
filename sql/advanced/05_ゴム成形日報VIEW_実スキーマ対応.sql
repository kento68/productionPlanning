-- ==================================================
-- ゴム成形日報 dailymoldingworkg.products の読取専用連携VIEW
-- 基準：2026-10-26『最新版_45カラム統合.sql』
-- 元のproducts・日報入力ロジックは変更しない。
-- 品番列は使用しない。part_codeは既存連携形式との互換のため空欄で返す。
-- 注意: products.flag の承認意味とmachinetimeの単位は未確定。
--       定期同期を有効化する前に必ず現場で確認する。
-- ==================================================
USE dailymoldingworkg;

CREATE OR REPLACE VIEW production_planning_actuals_v1 AS
SELECT
    'RUBBER_DAILY' AS source_system,
    CAST(p.id AS CHAR(180)) AS source_record_id,
    'S' AS source_line,
    p.workperformancedate AS actual_date,
    LEFT(TRIM(p.machinecode),100) AS machine_code,
    LEFT(TRIM(p.arrangementnumber),100) AS order_no,
    CAST('' AS CHAR(150)) AS part_code,
    CAST(GREATEST(COALESCE(p.numbernodefectiveproducts,0),0) AS DECIMAL(18,6)) AS good_qty,
    CAST(GREATEST(COALESCE(p.totalnumberdefects,0),0) AS DECIMAL(18,6)) AS defect_qty,
    CAST(COALESCE(p.machinetime,p.workmantime,0) AS DECIMAL(18,6)) AS work_hours,
    CAST(NULL AS DATETIME) AS source_updated_at
FROM products p
WHERE p.workperformancedate IS NOT NULL;

-- 事前確認
SELECT flag,COUNT(*) AS row_count FROM products GROUP BY flag ORDER BY flag;
SELECT machinecode,COUNT(*) AS row_count FROM products GROUP BY machinecode ORDER BY row_count DESC LIMIT 50;
SELECT * FROM production_planning_actuals_v1 ORDER BY actual_date DESC LIMIT 10;
