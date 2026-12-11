CREATE OR REPLACE PACKAGE pkg_load AS
    g_loading  BOOLEAN := FALSE;

    c_batch_limit  CONSTANT PLS_INTEGER := 1000;

    c_real_file    CONSTANT VARCHAR2(100) := 'beef_quality_4_classes.csv';

    c_test_file    CONSTANT VARCHAR2(100) := 'bad_rows.csv';

    PROCEDURE run_load (p_user_id IN NUMBER, p_test_file IN VARCHAR2 DEFAULT 'N');

    PROCEDURE print_report (p_load_run_id IN NUMBER);
END pkg_load;
/
