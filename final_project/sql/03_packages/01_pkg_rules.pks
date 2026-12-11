CREATE OR REPLACE PACKAGE pkg_rules AS
    c_mq_min              CONSTANT NUMBER := 0;
    c_mq_max              CONSTANT NUMBER := 4095;
    c_temp_min            CONSTANT NUMBER := -10;
    c_temp_max            CONSTANT NUMBER := 60;
    c_hum_min             CONSTANT NUMBER := 0;
    c_hum_max             CONSTANT NUMBER := 100;

    c_max_jump_pct        CONSTANT NUMBER := 50;

    c_spoiled_tvc         CONSTANT NUMBER := 5;

    c_approval_valid_min  CONSTANT NUMBER := 120;

    c_min_reason_len      CONSTANT NUMBER := 10;

    c_warn_minutes        CONSTANT NUMBER := 120;

    c_max_storage_temp    CONSTANT NUMBER := 7;

    c_train_pct           CONSTANT NUMBER := 70;
END pkg_rules;
/
