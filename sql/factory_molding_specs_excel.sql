-- 滋賀工場 工程表 Ver2.07.xlsm Feuil1!E5以降 / Feuil2!A2以降から抽出。
-- 物理設備14台: L1,L2,P1,P2,P5,P6,P9,P11,SW1,SW2,T1,T2,T3,V1。
-- 提供SQLの全角・ハイフン表記はアプリで照合。既存13台は更新しません。
-- T1はFeuil2!A319:A321のみに存在。名称・仕様の未確認値を推測しません。
-- 段取（Feuil2!A396）は補助行のため物理設備に含めません。
INSERT INTO factory_molding_specs.machines(factory,category,machine_code,asplas_machine_code,machine_name)
SELECT '滋賀工場','樹脂','T1','T1','T1'
WHERE NOT EXISTS (SELECT 1 FROM factory_molding_specs.machines WHERE factory='滋賀工場' AND category='樹脂' AND (machine_code IN ('T1','T-1','Ｔ１','Ｔ－１') OR asplas_machine_code='T1'));
