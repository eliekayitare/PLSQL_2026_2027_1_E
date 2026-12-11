CREATE OR REPLACE PACKAGE pkg_tourism AS

    FUNCTION total_observations RETURN NUMBER;

    PROCEDURE process_data;

END pkg_tourism;
/

CREATE OR REPLACE PACKAGE BODY pkg_tourism AS

    FUNCTION total_observations RETURN NUMBER IS
        v_total NUMBER;
    BEGIN
        SELECT COUNT(*) INTO v_total
        FROM tourism_observations;

        RETURN v_total;
    END;

    PROCEDURE process_data IS
    BEGIN
        pr_process_dataset;
    END;

END pkg_tourism;
/

SHOW ERRORS PACKAGE pkg_tourism;

SHOW ERRORS PACKAGE BODY pkg_tourism;

SELECT pkg_tourism.total_observations()
AS total_observations
FROM dual;

SELECT name, line, text
FROM user_source
WHERE type = 'PROCEDURE'
AND (
    UPPER(text) LIKE '%BULK COLLECT%'
    OR UPPER(text) LIKE '%FORALL%'
)
ORDER BY name, line;