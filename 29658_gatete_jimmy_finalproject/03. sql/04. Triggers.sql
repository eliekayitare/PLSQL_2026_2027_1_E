-- 3. Trigger 1: Calculate student_teacher_ratio & overcrowding flag + raise alert when high
CREATE OR REPLACE TRIGGER trg_enr_calc_ratios_alert
BEFORE INSERT OR UPDATE OF enrolled_students, teacher_count ON enrollments
FOR EACH ROW
DECLARE
    v_teachers NUMBER;
    v_ratio    NUMBER(8,2);
    v_crowd    VARCHAR2(1);
BEGIN
    v_teachers := CASE WHEN NVL(:NEW.teacher_count, 0) <= 0 THEN 25 ELSE :NEW.teacher_count END;
    :NEW.teacher_count := v_teachers;

    v_ratio := ROUND(NVL(:NEW.enrolled_students, 0) / v_teachers, 2);
    v_crowd := CASE WHEN v_ratio > 40 OR NVL(:NEW.enrolled_students, 0) > 1000 THEN 'Y' ELSE 'N' END;

    :NEW.student_teacher_ratio := v_ratio;
    :NEW.overcrowded_flag      := v_crowd;

    IF v_crowd = 'Y' THEN
        INSERT INTO alerts_and_budgets (
            school_id, year_id, alert_type, severity, alert_message, status
        ) VALUES (
            :NEW.school_id,
            :NEW.year_id,
            'OVERCROWDING',
            'HIGH',
            'Enrollment=' || :NEW.enrolled_students || ', ratio=' || v_ratio || ' exceeds threshold.',
            'OPEN'
        );
    END IF;
END;
/

-- 4. Trigger 2: Compute textbook shortage & log alert when shortage > 0
CREATE OR REPLACE TRIGGER trg_textbook_calc_gap_alert
BEFORE INSERT OR UPDATE OF required_qty, distributed_qty ON textbook_allocations
FOR EACH ROW
DECLARE
    v_shortage NUMBER;
BEGIN
    v_shortage := GREATEST(NVL(:NEW.required_qty, 0) - NVL(:NEW.distributed_qty, 0), 0);
    :NEW.shortage_qty := v_shortage;

    IF v_shortage > 0 THEN
        INSERT INTO alerts_and_budgets (
            school_id, year_id, alert_type, severity, alert_message, status
        ) VALUES (
            :NEW.school_id,
            :NEW.year_id,
            'TEXTBOOK_SHORTAGE',
            'MEDIUM',
            NVL(:NEW.subject_name, 'General') || ' shortage of ' || v_shortage || ' textbooks.',
            'OPEN'
        );
    END IF;
END;
/

-- 5. Trigger 3: Prevent reducing school annual_budget below 10,000 and audit changes
CREATE OR REPLACE TRIGGER trg_school_budget_guard
BEFORE UPDATE OF annual_budget ON schools
FOR EACH ROW
BEGIN
    IF :NEW.annual_budget < 10000 THEN
        RAISE_APPLICATION_ERROR(-20010, 'Automatic rule blocked: school annual_budget cannot be below 10,000.');
    END IF;
END;
/

-- 6. Trigger 4: Block staffing rows for inactive schools
CREATE OR REPLACE TRIGGER trg_staff_active_guard
BEFORE INSERT OR UPDATE OF school_id ON staffing_records
FOR EACH ROW
DECLARE
    v_stat schools.accreditation_stat%TYPE;
BEGIN
    SELECT UPPER(NVL(accreditation_stat, 'ACTIVE'))
    INTO v_stat
    FROM schools
    WHERE school_id = :NEW.school_id;

    IF v_stat <> 'ACTIVE' THEN
        RAISE_APPLICATION_ERROR(-20011, 'Automatic rule blocked: cannot assign staff to non-ACTIVE school ' || :NEW.school_id);
    END IF;
END;
/