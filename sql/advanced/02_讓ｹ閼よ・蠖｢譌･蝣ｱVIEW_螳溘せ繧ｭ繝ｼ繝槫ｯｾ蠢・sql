-- ==================================================
-- ① 樹脂成形日報の読み取り専用連携VIEW
-- 対象DB: dailymoldingwork （実際の2026-10-17 schema を参照）
-- 元テーブル products は変更しない。ビュー名だけ追加。
-- VIEW作成前に現行テーブルの列と機械コード表記を確認すること。
-- ※ このVIEWは日報の承認フラグが未特定のため、承認済みだけには絞っていない。
-- ※ 実際の運用では承認済み判定条件を加えてから自動同期をONにすること。
-- 手配番号のみで紐づけるため、品番列には依存せずpart_codeは空欄とする。
-- ==================================================

USE dailymoldingwork;

CREATE OR REPLACE VIEW production_planning_actuals_v1 AS
SELECT
    'RESIN_DAILY' AS source_system,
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
WHERE p.workperformancedate IS NOT NULL
UNION ALL
SELECT
    'RESIN_DAILY' AS source_system,
    CAST(p.id AS CHAR(180)) AS source_record_id,
    'R' AS source_line,
    p.workperformancedate AS actual_date,
    LEFT(TRIM(p.machinecode),100) AS machine_code,
    LEFT(TRIM(p.arrangementnumber_R),100) AS order_no,
    CAST('' AS CHAR(150)) AS part_code,
    CAST(COALESCE(NULLIF(TRIM(p.numbernodefectiveproducts_R),''),'0') AS DECIMAL(18,6)) AS good_qty,
    CAST(COALESCE(NULLIF(TRIM(p.totalnumberdefects_R),''),'0') AS DECIMAL(18,6)) AS defect_qty,
    CAST(0 AS DECIMAL(18,6)) AS work_hours,
    CAST(NULL AS DATETIME) AS source_updated_at
FROM products p
WHERE p.workperformancedate IS NOT NULL
  AND TRIM(p.arrangementnumber_R)<>''
  AND COALESCE(NULLIF(TRIM(p.numbernodefectiveproducts_R),''),'0') REGEXP '^[0-9]+$'
  AND COALESCE(NULLIF(TRIM(p.totalnumberdefects_R),''),'0') REGEXP '^[0-9]+$';

-- 確認: SELECT * FROM production_planning_actuals_v1 ORDER BY actual_date DESC LIMIT 10;
-- DBログインはSELECT権限のみに制限し、このVIEWに対してもSELECTのみを付与する。

-- VIEWから除外されるMulti明細の監査。件数がある場合は元日報を確認する。
SELECT COUNT(*) AS excluded_multi_invalid_qty FROM products p
 WHERE p.workperformancedate IS NOT NULL AND TRIM(p.arrangementnumber_R)<>''
 AND (COALESCE(NULLIF(TRIM(p.numbernodefectiveproducts_R),''),'0') NOT REGEXP '^[0-9]+$'
 OR COALESCE(NULLIF(TRIM(p.totalnumberdefects_R),''),'0') NOT REGEXP '^[0-9]+$');
