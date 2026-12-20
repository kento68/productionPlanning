USE production_schedule;
-- INSERT IGNOREで利用者が変更した設備色を上書きしない。Excel ColorIndexをRGBに対応付ける。
INSERT IGNORE INTO machines(code,label,color,updated_by) VALUES
('L1','L1','#00CCFF','setup'),('L2','L2','#CCFFFF','setup'),('P1','P1','#FF6600','setup'),('P11','P11','#CCFFCC','setup'),
('P2','P2','#FFFF99','setup'),('P5','P5','#99CCFF','setup'),('P6','P6','#FF99CC','setup'),('P9','P9','#CC99FF','setup'),
('SW1','SW1','#FFCC99','setup'),('SW2','SW2','#3366FF','setup'),('T1','T1','#33CCCC','setup'),('T2','T2','#99CC00','setup'),
('T3','T3','#FFCC00','setup'),('V1','V1','#FF9900','setup'),('段取','段取','#777777','setup');
-- 久しぶり生産の閾値はExcel L7/L9の移行で投入する。
-- タイムゾーンはAsia/Tokyo固定、外部定期処理はTomcat環境変数で初期無効にする。
