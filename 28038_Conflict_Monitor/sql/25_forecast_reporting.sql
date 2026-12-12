-- Run as CONFLICT_MONITOR after project_security and the analyst account exist.
-- No forecast data is inserted or committed; values are calculated from incidents.
CREATE OR REPLACE PACKAGE forecast_reports AUTHID DEFINER AS
    PROCEDURE show_annual_forecast;
END forecast_reports;
/
SHOW ERRORS PACKAGE forecast_reports;

CREATE OR REPLACE PACKAGE BODY forecast_reports AS
    PROCEDURE require_reader IS
    BEGIN
        BEGIN
            project_security.require_role('ANALYST');
        EXCEPTION WHEN OTHERS THEN
            IF SQLCODE = -20011 THEN
                project_security.require_role('ADMIN');
            ELSE
                RAISE;
            END IF;
        END;
    END;

    PROCEDURE show_annual_forecast IS
        l_2023 NUMBER;
        l_2024 NUMBER;
        l_2025 NUMBER;
        l_2026 NUMBER;
        l_2027 NUMBER;
        l_2028 NUMBER;
        l_2029 NUMBER;
    BEGIN
        require_reader;
        SELECT COUNT(CASE WHEN event_year = 2023 THEN 1 END),
               COUNT(CASE WHEN event_year = 2024 THEN 1 END),
               COUNT(CASE WHEN event_year = 2025 THEN 1 END)
        INTO l_2023, l_2024, l_2025
        FROM incidents;
        IF l_2023 = 0 OR l_2024 = 0 OR l_2025 = 0 THEN
            RAISE_APPLICATION_ERROR(-20601, 'Forecast needs loaded events for each year from 2023 through 2025.');
        END IF;
        -- Recursive predictions, not observed incident counts.
        l_2026 := (l_2023 + l_2024 + l_2025) / 3;
        l_2027 := (l_2024 + l_2025 + l_2026) / 3;
        l_2028 := (l_2025 + l_2026 + l_2027) / 3;
        l_2029 := (l_2026 + l_2027 + l_2028) / 3;
        DBMS_OUTPUT.PUT_LINE('Annual recorded-event projections, all eight countries');
        DBMS_OUTPUT.PUT_LINE('Data cutoff: 2025; 2026 is an unobserved intermediate estimate.');
        DBMS_OUTPUT.PUT_LINE('Method: recursively updated three-year average.');
        DBMS_OUTPUT.PUT_LINE('2027: ' || TO_CHAR(ROUND(l_2027, 1), 'FM99999990D0') || ' projected events');
        DBMS_OUTPUT.PUT_LINE('2028: ' || TO_CHAR(ROUND(l_2028, 1), 'FM99999990D0') || ' projected events');
        DBMS_OUTPUT.PUT_LINE('2029: ' || TO_CHAR(ROUND(l_2029, 1), 'FM99999990D0') || ' projected events');
        DBMS_OUTPUT.PUT_LINE('Historical-data projections, not current conditions or specific attacks.');
        DBMS_OUTPUT.PUT_LINE('Compare against analysis/annual_forecast.py before interpretation.');
    END;
END forecast_reports;
/
SHOW ERRORS PACKAGE BODY forecast_reports;
GRANT EXECUTE ON forecast_reports TO conflict_analyst;
