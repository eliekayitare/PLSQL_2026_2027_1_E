CREATE OR REPLACE DIRECTORY coldwatch_py_data AS '&data_dir';
GRANT READ, WRITE ON DIRECTORY coldwatch_py_data TO &cw_user;

PROMPT Directory COLDWATCH_PY_DATA -> &data_dir
