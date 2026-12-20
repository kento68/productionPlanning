-- 既存稼働DB専用。運用前にバックアップを取り、接続先の工場別DBを選択して一度だけ実行する。
-- production_schedule / production_schedule_shiga / production_schedule_shiga_rubber / production_schedule_yamaguchi の該当DBのみ実行。
-- 例：USE production_schedule_shiga;
-- 既存の全計画は既定値「生産」として保持し、元データに影響を与えない。
ALTER TABLE production_plans
  ADD COLUMN work_type VARCHAR(40) NOT NULL DEFAULT '生産' AFTER display_name;
-- 再実行すると Duplicate column name エラーになるため、同じDBには二度実行しない。
