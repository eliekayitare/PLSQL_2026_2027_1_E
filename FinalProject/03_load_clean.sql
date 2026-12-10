/*
  Project : Youth Jobs Tracker
  Student : Keza Uluat Kendra (29083)
  Course  : INSY 8311 Database Development with PL/SQL
  File    : 03_load_clean.sql
  Purpose : Clean the raw staging data and load it into the project tables.
            Good rows go to PERSONS, bad rows go to LOAD_REJECTS with a reason,
            and a load report is printed at the end.
  Run as  : youth_jobs

  Data problems found in the NISR file and how each one is handled:
    MISSING_VALUE        person id, district or sex is empty           -> rejected
    DUPLICATE_PERSON     same person visited in more than one quarter  -> first copy kept, others rejected
    BAD_AGE              age is not a number                            -> rejected
    UNDER_WORKING_AGE    person is under 16 and has no labour status    -> rejected (outside the survey's working age)
    AGE_STATUS_MISMATCH  person is 14-15 but has a "16+" labour status  -> rejected (breaks business rule 1)
    MISSING_STATUS       person is 16+ but has no labour status         -> rejected
    UNKNOWN_DISTRICT     district name not found in DISTRICTS           -> rejected
    MISSING_EDUCATION    education level is empty                       -> rejected
    MISSING_HOURS        employed person with no working hours          -> rejected
    BAD_HOURS            more than 168 hours in a week                  -> rejected (breaks business rule 3)
    Long hours (85-168)  possible but unusual                           -> kept, marked long_hours_flag = 'Y'
    Messy text           extra spaces and underscores in occupations    -> cleaned with TRIM and REPLACE
*/

SET SERVEROUTPUT ON

CREATE OR REPLACE PACKAGE pkg_load AS
  g_loading BOOLEAN := FALSE;
  PROCEDURE fill_lookups;
  PROCEDURE run_load;
END pkg_load;
/

CREATE OR REPLACE PACKAGE BODY pkg_load AS

  CURSOR c_staging IS
    SELECT person_id, household_id, province, district, urban_rural, sex, age,
           education, labour_status, occupation, sector, usual_hours,
           survey_weight, survey_year,
           ROW_NUMBER() OVER (PARTITION BY person_id ORDER BY ROWID) AS copy_no
    FROM stg_lfs;

  TYPE t_staging IS TABLE OF c_staging%ROWTYPE;
  TYPE t_persons IS TABLE OF persons%ROWTYPE;
  TYPE t_text    IS TABLE OF VARCHAR2(200);

  FUNCTION is_number (p_value VARCHAR2) RETURN BOOLEAN IS
    v_number NUMBER;
  BEGIN
    IF p_value IS NULL THEN
      RETURN FALSE;
    END IF;
    v_number := TO_NUMBER(p_value);
    RETURN TRUE;
  EXCEPTION
    WHEN VALUE_ERROR THEN
      RETURN FALSE;
  END is_number;

  FUNCTION clean_text (p_value VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN TRIM(REPLACE(p_value, '_', ' '));
  END clean_text;

  FUNCTION clean_status (p_value VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    IF LOWER(TRIM(p_value)) = 'employed' THEN
      RETURN 'Employed';
    ELSIF LOWER(TRIM(p_value)) = 'unemployed' THEN
      RETURN 'Unemployed';
    ELSIF LOWER(TRIM(p_value)) = 'out of labour force' THEN
      RETURN 'Out of labour force';
    ELSE
      RETURN NULL;
    END IF;
  END clean_status;

  FUNCTION get_district_id (p_name VARCHAR2) RETURN NUMBER IS
    v_id NUMBER;
  BEGIN
    SELECT district_id INTO v_id FROM districts WHERE district_name = TRIM(p_name);
    RETURN v_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN NULL;
  END get_district_id;

  FUNCTION get_education_id (p_name VARCHAR2) RETURN NUMBER IS
    v_id NUMBER;
  BEGIN
    SELECT education_id INTO v_id FROM education_levels WHERE education_name = TRIM(p_name);
    RETURN v_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN NULL;
  END get_education_id;

  FUNCTION get_occupation_id (p_name VARCHAR2) RETURN NUMBER IS
    v_id    NUMBER;
    v_clean VARCHAR2(200);
  BEGIN
    IF p_name IS NULL THEN
      RETURN NULL;
    END IF;
    v_clean := clean_text(p_name);
    SELECT occupation_id INTO v_id FROM occupations WHERE occupation_name = v_clean;
    RETURN v_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN NULL;
  END get_occupation_id;

  PROCEDURE fill_lookups IS
  BEGIN
    INSERT INTO provinces (province_name)
    SELECT DISTINCT TRIM(s.province)
    FROM stg_lfs s
    WHERE s.province IS NOT NULL
      AND NOT EXISTS (SELECT 1 FROM provinces p WHERE p.province_name = TRIM(s.province));

    INSERT INTO districts (district_name, province_id)
    SELECT d.district_name, p.province_id
    FROM (SELECT TRIM(district) AS district_name, MIN(TRIM(province)) AS province_name
          FROM stg_lfs
          WHERE district IS NOT NULL
          GROUP BY TRIM(district)) d
    JOIN provinces p ON p.province_name = d.province_name
    WHERE NOT EXISTS (SELECT 1 FROM districts x WHERE x.district_name = d.district_name);

    INSERT INTO education_levels (education_name)
    SELECT DISTINCT TRIM(s.education)
    FROM stg_lfs s
    WHERE s.education IS NOT NULL
      AND NOT EXISTS (SELECT 1 FROM education_levels e WHERE e.education_name = TRIM(s.education));

    INSERT INTO occupations (occupation_name)
    SELECT DISTINCT TRIM(REPLACE(s.occupation, '_', ' '))
    FROM stg_lfs s
    WHERE s.occupation IS NOT NULL
      AND NOT EXISTS (SELECT 1 FROM occupations o
                      WHERE o.occupation_name = TRIM(REPLACE(s.occupation, '_', ' ')));

    COMMIT;
  END fill_lookups;

  PROCEDURE run_load IS
    v_run_id      NUMBER;
    v_rows        t_staging;
    v_good        t_persons := t_persons();
    v_person      persons%ROWTYPE;
    v_rej_reason  t_text := t_text();
    v_rej_person  t_text := t_text();
    v_rej_dist    t_text := t_text();
    v_rej_age     t_text := t_text();
    v_rej_status  t_text := t_text();
    v_rej_hours   t_text := t_text();
    v_reason      VARCHAR2(30);
    v_age         NUMBER;
    v_hours       NUMBER;
    v_status      VARCHAR2(20);
    v_district_id NUMBER;
    v_edu_id      NUMBER;
    v_read        NUMBER := 0;
    v_loaded      NUMBER := 0;
    v_rejected    NUMBER := 0;
    v_start       DATE := SYSDATE;
  BEGIN
    g_loading := TRUE;

    fill_lookups;

    DELETE FROM persons;

    INSERT INTO load_runs (started_at) VALUES (v_start)
    RETURNING load_run_id INTO v_run_id;

    OPEN c_staging;
    LOOP
      FETCH c_staging BULK COLLECT INTO v_rows LIMIT 1000;
      EXIT WHEN v_rows.COUNT = 0;

      FOR i IN 1 .. v_rows.COUNT LOOP
        v_read        := v_read + 1;
        v_reason      := NULL;
        v_hours       := NULL;
        v_district_id := NULL;
        v_edu_id      := NULL;

        IF NOT is_number(v_rows(i).person_id) OR v_rows(i).district IS NULL OR v_rows(i).sex IS NULL THEN
          v_reason := 'MISSING_VALUE';
        ELSIF v_rows(i).copy_no > 1 THEN
          v_reason := 'DUPLICATE_PERSON';
        ELSIF NOT is_number(v_rows(i).age) THEN
          v_reason := 'BAD_AGE';
        ELSE
          v_age         := TO_NUMBER(v_rows(i).age);
          v_status      := clean_status(v_rows(i).labour_status);
          v_district_id := get_district_id(v_rows(i).district);
          v_edu_id      := get_education_id(v_rows(i).education);
          IF is_number(v_rows(i).usual_hours) THEN
            v_hours := TO_NUMBER(v_rows(i).usual_hours);
          END IF;

          IF v_age < 16 AND v_status IS NULL THEN
            v_reason := 'UNDER_WORKING_AGE';
          ELSIF v_age < 16 THEN
            v_reason := 'AGE_STATUS_MISMATCH';
          ELSIF v_status IS NULL THEN
            v_reason := 'MISSING_STATUS';
          ELSIF v_district_id IS NULL THEN
            v_reason := 'UNKNOWN_DISTRICT';
          ELSIF v_edu_id IS NULL THEN
            v_reason := 'MISSING_EDUCATION';
          ELSIF v_status = 'Employed' AND v_hours IS NULL THEN
            v_reason := 'MISSING_HOURS';
          ELSIF v_hours > 168 THEN
            v_reason := 'BAD_HOURS';
          END IF;
        END IF;

        IF v_reason IS NULL THEN
          v_person.person_id     := TO_NUMBER(v_rows(i).person_id);
          v_person.household_id  := TO_NUMBER(v_rows(i).household_id);
          v_person.district_id   := v_district_id;
          v_person.area_type     := TRIM(v_rows(i).urban_rural);
          v_person.sex           := TRIM(v_rows(i).sex);
          v_person.age           := v_age;
          v_person.education_id  := v_edu_id;
          v_person.labour_status := v_status;
          v_person.occupation_id := get_occupation_id(v_rows(i).occupation);
          v_person.sector        := TRIM(v_rows(i).sector);
          v_person.usual_hours   := v_hours;
          v_person.survey_weight := TO_NUMBER(v_rows(i).survey_weight);
          v_person.survey_year   := TO_NUMBER(v_rows(i).survey_year);
          IF v_hours > 84 THEN
            v_person.long_hours_flag := 'Y';
          ELSE
            v_person.long_hours_flag := 'N';
          END IF;
          v_good.EXTEND;
          v_good(v_good.COUNT) := v_person;
        ELSE
          v_rej_reason.EXTEND; v_rej_reason(v_rej_reason.COUNT) := v_reason;
          v_rej_person.EXTEND; v_rej_person(v_rej_person.COUNT) := v_rows(i).person_id;
          v_rej_dist.EXTEND;   v_rej_dist(v_rej_dist.COUNT)     := v_rows(i).district;
          v_rej_age.EXTEND;    v_rej_age(v_rej_age.COUNT)       := v_rows(i).age;
          v_rej_status.EXTEND; v_rej_status(v_rej_status.COUNT) := v_rows(i).labour_status;
          v_rej_hours.EXTEND;  v_rej_hours(v_rej_hours.COUNT)   := v_rows(i).usual_hours;
        END IF;
      END LOOP;

      FORALL j IN 1 .. v_good.COUNT
        INSERT INTO persons VALUES v_good(j);

      FORALL j IN 1 .. v_rej_reason.COUNT
        INSERT INTO load_rejects (load_run_id, reason, raw_person_id, raw_district, raw_age, raw_status, raw_hours)
        VALUES (v_run_id, v_rej_reason(j), v_rej_person(j), v_rej_dist(j), v_rej_age(j), v_rej_status(j), v_rej_hours(j));

      v_loaded   := v_loaded + v_good.COUNT;
      v_rejected := v_rejected + v_rej_reason.COUNT;

      v_good.DELETE;
      v_rej_reason.DELETE;
      v_rej_person.DELETE;
      v_rej_dist.DELETE;
      v_rej_age.DELETE;
      v_rej_status.DELETE;
      v_rej_hours.DELETE;
    END LOOP;
    CLOSE c_staging;

    UPDATE load_runs
    SET finished_at   = SYSDATE,
        rows_read     = v_read,
        rows_loaded   = v_loaded,
        rows_rejected = v_rejected
    WHERE load_run_id = v_run_id;

    COMMIT;
    g_loading := FALSE;

    DBMS_OUTPUT.PUT_LINE('Load run ' || v_run_id || ' started ' || TO_CHAR(v_start, 'DD-MON-YYYY HH24:MI:SS'));
    DBMS_OUTPUT.PUT_LINE(RPAD('Rows read from staging ', 32, '.') || ' ' || v_read);
    DBMS_OUTPUT.PUT_LINE(RPAD('Rows loaded into PERSONS ', 32, '.') || ' ' || v_loaded);
    DBMS_OUTPUT.PUT_LINE(RPAD('Rows rejected ', 32, '.') || ' ' || v_rejected);
    DBMS_OUTPUT.PUT_LINE('Rejected by reason:');
    FOR r IN (SELECT reason, COUNT(*) AS total
              FROM load_rejects
              WHERE load_run_id = v_run_id
              GROUP BY reason
              ORDER BY total DESC) LOOP
      DBMS_OUTPUT.PUT_LINE('  ' || RPAD(r.reason || ' ', 30, '.') || ' ' || r.total);
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('Load finished (BULK COLLECT LIMIT 1000, FORALL)');

  EXCEPTION
    WHEN OTHERS THEN
      g_loading := FALSE;
      IF c_staging%ISOPEN THEN
        CLOSE c_staging;
      END IF;
      ROLLBACK;
      DBMS_OUTPUT.PUT_LINE('Load failed: ' || SQLERRM);
      RAISE;
  END run_load;

END pkg_load;
/

EXEC pkg_load.run_load;

SELECT 'PROVINCES' AS table_name, COUNT(*) AS total_rows FROM provinces
UNION ALL SELECT 'DISTRICTS', COUNT(*) FROM districts
UNION ALL SELECT 'EDUCATION_LEVELS', COUNT(*) FROM education_levels
UNION ALL SELECT 'OCCUPATIONS', COUNT(*) FROM occupations
UNION ALL SELECT 'PERSONS', COUNT(*) FROM persons;

SELECT reason, raw_person_id, raw_district, raw_age, raw_status, raw_hours
FROM load_rejects
WHERE reason IN ('AGE_STATUS_MISMATCH', 'DUPLICATE_PERSON')
  AND ROWNUM <= 6;
