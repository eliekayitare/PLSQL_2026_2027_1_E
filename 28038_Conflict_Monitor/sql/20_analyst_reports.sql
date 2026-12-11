-- Role-checked SQL Developer reporting interface.
CREATE OR REPLACE PACKAGE analyst_reports AUTHID DEFINER AS
    FUNCTION country_year_events(p_country VARCHAR2, p_year NUMBER) RETURN NUMBER;
    PROCEDURE show_country_year(p_country VARCHAR2, p_year NUMBER);
    PROCEDURE show_top_regions(p_limit NUMBER DEFAULT 10);
    PROCEDURE show_violence_counts;
    PROCEDURE show_regional_alerts;
END analyst_reports;
/
SHOW ERRORS PACKAGE analyst_reports;

CREATE OR REPLACE PACKAGE BODY analyst_reports AS
    PROCEDURE require_reader IS
    BEGIN
        BEGIN project_security.require_role('ANALYST');
        EXCEPTION WHEN OTHERS THEN
            IF SQLCODE = -20011 THEN project_security.require_role('ADMIN'); ELSE RAISE; END IF;
        END;
    END;

    FUNCTION country_year_events(p_country VARCHAR2, p_year NUMBER) RETURN NUMBER IS
        l_country_id NUMBER; l_count NUMBER;
    BEGIN
        require_reader;
        IF p_country IS NULL OR p_year IS NULL OR p_year <> TRUNC(p_year) OR p_year < 1989 OR p_year > 2025 THEN
            RAISE_APPLICATION_ERROR(-20401, 'Choose a country and a year from 1989 through 2025.');
        END IF;
        SELECT country_id INTO l_country_id FROM countries WHERE UPPER(country_name) = UPPER(TRIM(p_country));
        SELECT COUNT(*) INTO l_count FROM incidents WHERE country_id = l_country_id AND event_year = p_year;
        RETURN l_count;
    EXCEPTION WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20402, 'Country is not in the project scope.');
    END;

    PROCEDURE show_country_year(p_country VARCHAR2, p_year NUMBER) IS
        l_count NUMBER;
    BEGIN
        l_count := country_year_events(p_country, p_year);
        DBMS_OUTPUT.PUT_LINE(TRIM(p_country) || ' - ' || p_year || ': ' || l_count || ' recorded events.');
    END;

    PROCEDURE show_top_regions(p_limit NUMBER DEFAULT 10) IS
        l_n NUMBER := 0;
    BEGIN
        require_reader;
        IF p_limit IS NULL OR p_limit < 1 OR p_limit > 100 OR p_limit <> TRUNC(p_limit) THEN
            RAISE_APPLICATION_ERROR(-20403, 'Choose a whole number from 1 to 100.');
        END IF;
        DBMS_OUTPUT.PUT_LINE('Regions by recorded estimated civilian fatalities:');
        FOR r IN (SELECT country_name, region, civilian_deaths FROM v_location_harm
                  WHERE region <> 'Not recorded' ORDER BY civilian_deaths DESC, country_name, region) LOOP
            EXIT WHEN l_n >= p_limit;
            l_n := l_n + 1;
            DBMS_OUTPUT.PUT_LINE(r.country_name || ' | ' || r.region || ' | ' || r.civilian_deaths);
        END LOOP;
    END;

    PROCEDURE show_violence_counts IS
    BEGIN
        require_reader;
        FOR r IN (SELECT violence_type, SUM(event_count) events FROM v_violence_summary GROUP BY violence_type ORDER BY violence_type) LOOP
            DBMS_OUTPUT.PUT_LINE('Violence category ' || r.violence_type || ': ' || r.events || ' recorded events.');
        END LOOP;
    END;

    PROCEDURE show_regional_alerts IS
        l_count NUMBER := 0;
    BEGIN
        require_reader;
        FOR r IN (SELECT alert_id, country_name, region_name, alert_month, event_count, status
                  FROM v_regional_alert_summary ORDER BY alert_month DESC, alert_id) LOOP
            l_count := l_count + 1;
            DBMS_OUTPUT.PUT_LINE('ID ' || r.alert_id || ' | ' || r.country_name || ' | ' || r.region_name ||
                ' | ' || TO_CHAR(r.alert_month, 'YYYY-MM') || ' | ' || r.event_count || ' events | ' || r.status);
        END LOOP;
        IF l_count = 0 THEN DBMS_OUTPUT.PUT_LINE('No regional alerts have been generated.'); END IF;
    END;
END analyst_reports;
/
SHOW ERRORS PACKAGE BODY analyst_reports;

GRANT EXECUTE ON analyst_reports TO conflict_analyst;
