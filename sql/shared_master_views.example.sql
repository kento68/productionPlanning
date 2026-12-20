-- 任意の接続例。実行前にDB名と列名を実環境で照合する。自動実行しない。
-- 既存テーブルの構造やデータを変更せず、新規スキーマへ参照ビューだけを作成する。
-- schema.sqlの実行後、同一MySQLサーバー上の既存マスタを共用する場合の例。
USE production_schedule;

-- 列名が異なる既存品番マスタを使う場合、ここで同じ列名へ対応付けられる。
-- 対応設定：PRODUCTION_PARTS_SCHEMA=production_schedule / PRODUCTION_PARTS_TABLE=v_existing_parts
CREATE OR REPLACE SQL SECURITY INVOKER VIEW v_existing_parts AS
 SELECT id, partnumber, partname, takenumber
 FROM dailymoldingworkg.partnumbermaster;

-- ユーザー表はコピーせず参照する。PINは認証DAOで照合し、一覧APIへ返さない。
-- 対応設定：PRODUCTION_USER_SCHEMA=production_schedule / PRODUCTION_USER_TABLE=v_existing_users
CREATE OR REPLACE SQL SECURITY INVOKER VIEW v_existing_users AS
 SELECT userid, name, department, pin, authority, `condition`
 FROM user_master.users;

-- INVOKER方式なので、接続ユーザーには参照元テーブルへのSELECT権限が必要。
-- 実行アカウントには既存マスタへのINSERT/UPDATE/DELETE権限を付与しない。
