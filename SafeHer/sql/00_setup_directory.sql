
CREATE OR REPLACE DIRECTORY safeher_dir AS 'C:\SafeHer_data';

GRANT READ, WRITE ON DIRECTORY safeher_dir TO safeher;

SELECT directory_name, directory_path
FROM   all_directories
WHERE  directory_name = 'SAFEHER_DIR';