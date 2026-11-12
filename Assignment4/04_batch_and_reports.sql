-- =====================================================
-- 1. PROCEDURE: pr_recalculate_all_gpas
-- Purpose : Recalculates GPAs for active students.
-- Params  :
--   p_min_graded IN NUMBER DEFAULT 1
--   p_changed    OUT NUMBER
--   p_unchanged  OUT NUMBER
-- Returns : Number of changed and unchanged GPAs.
-- Rules   : R7, R8, R9
-- Author  : Timee Niwe | ID: 20251SEN047
-- =====================================================

CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN NUMBER DEFAULT 1,
    p_changed    OUT NUMBER,
    p_unchanged  OUT NUMBER
)
IS
    v_graded_count NUMBER;
    v_old_gpa      students.gpa%TYPE;
    v_new_gpa      students.gpa%TYPE;
BEGIN
    p_changed := 0;
    p_unchanged := 0;

    FOR student_rec IN (
        SELECT student_id
        FROM students
        WHERE status = 'Active'
    )
    LOOP
        SELECT COUNT(*)
        INTO v_graded_count
        FROM enrollments
        WHERE student_id = student_rec.student_id
          AND score IS NOT NULL;

        IF v_graded_count >= p_min_graded THEN

            pr_recalculate_gpa(
                student_rec.student_id,
                v_old_gpa,
                v_new_gpa
            );

            IF v_new_gpa <> v_old_gpa THEN
                p_changed := p_changed + 1;
            ELSE
                p_unchanged := p_unchanged + 1;
            END IF;

        END IF;
    END LOOP;
END pr_recalculate_all_gpas;
/
-- =====================================================
-- 2. VERIFY: PR_RECALCULATE_ALL_GPAS
-- =====================================================

SELECT
    object_name,
    status
FROM user_objects
WHERE object_name = 'PR_RECALCULATE_ALL_GPAS'
  AND object_type = 'PROCEDURE';

  -- =====================================================
-- 3. PROCEDURE: pr_course_report
-- Purpose : Generates course reports by department.
-- Params  : p_department IN VARCHAR2 DEFAULT NULL
-- Returns : Course details, graded counts, averages,
--           grade distribution and department totals.
-- Rules   : R6, R9
-- Author  : Timee Niwe | ID: 20251SEN047
-- =====================================================

CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN VARCHAR2 DEFAULT NULL
)
IS
    -- Outer explicit cursor: retrieves courses.
    CURSOR c_courses IS
        SELECT course_id,
               course_code,
               course_name,
               instructor,
               department
        FROM courses
        WHERE p_department IS NULL
           OR department = p_department
        ORDER BY department, course_code;

    -- Inner parameterized cursor: retrieves enrollments.
    CURSOR c_enrollments (
        cp_course_id courses.course_id%TYPE
    ) IS
        SELECT score, grade
        FROM enrollments
        WHERE course_id = cp_course_id
          AND status = 'Active';

    v_seats_left   NUMBER;
    v_graded_count NUMBER;
    v_total_score  NUMBER;
    v_average      NUMBER;

    v_a NUMBER;
    v_b NUMBER;
    v_c NUMBER;
    v_d NUMBER;
    v_f NUMBER;

    v_dept         courses.department%TYPE;
    v_dept_total   NUMBER;
    
        v_course_id   courses.course_id%TYPE;
    v_course_code courses.course_code%TYPE;
    v_course_name courses.course_name%TYPE;
    v_instructor  courses.instructor%TYPE;
    v_department  courses.department%TYPE;
BEGIN
    OPEN c_courses;

    LOOP
        FETCH c_courses INTO
            v_course_id,
            v_course_code,
            v_course_name,
            v_instructor,
            v_department;

        EXIT WHEN c_courses%NOTFOUND;

        IF v_dept IS NULL OR v_dept <> v_department THEN

            IF v_dept IS NOT NULL THEN
                DBMS_OUTPUT.PUT_LINE(
                    'Department total for ' || v_dept ||
                    ': ' || v_dept_total
                );
            END IF;

            v_dept := v_department;
            v_dept_total := 0;

            DBMS_OUTPUT.PUT_LINE(' ');
            DBMS_OUTPUT.PUT_LINE('DEPARTMENT: ' || v_dept);
        END IF;

        v_seats_left := fn_seats_left(v_course_id);

        v_graded_count := 0;
        v_total_score := 0;

        v_a := 0;
        v_b := 0;
        v_c := 0;
        v_d := 0;
        v_f := 0;

        FOR enrollment_rec IN c_enrollments(v_course_id)
        LOOP
            IF enrollment_rec.score IS NOT NULL THEN

                v_graded_count := v_graded_count + 1;
                v_total_score := v_total_score + enrollment_rec.score;

                CASE enrollment_rec.grade
                    WHEN 'A' THEN v_a := v_a + 1;
                    WHEN 'B' THEN v_b := v_b + 1;
                    WHEN 'C' THEN v_c := v_c + 1;
                    WHEN 'D' THEN v_d := v_d + 1;
                    WHEN 'F' THEN v_f := v_f + 1;
                END CASE;

            END IF;
        END LOOP;

        IF v_graded_count > 0 THEN
            v_average := ROUND(v_total_score / v_graded_count, 2);
        ELSE
            v_average := 0;
        END IF;

        DBMS_OUTPUT.PUT_LINE('------------------------------------');
        DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_code ||
                             ' - ' || v_course_name);
        DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
        DBMS_OUTPUT.PUT_LINE('Seats left: ' || v_seats_left);
        DBMS_OUTPUT.PUT_LINE('Graded enrollments: ' || v_graded_count);
        DBMS_OUTPUT.PUT_LINE('Average score: ' || v_average);
        DBMS_OUTPUT.PUT_LINE(
            'Grades A:' || v_a ||
            ' B:' || v_b ||
            ' C:' || v_c ||
            ' D:' || v_d ||
            ' F:' || v_f
        );

        v_dept_total := v_dept_total + v_graded_count;

    END LOOP;

    CLOSE c_courses;

    IF v_dept IS NOT NULL THEN
        DBMS_OUTPUT.PUT_LINE(
            'Department total for ' || v_dept ||
            ': ' || v_dept_total
        );
    END IF;
END pr_course_report;
/
-- =====================================================
-- 4. VERIFY: PHASE 3 PROCEDURES
-- =====================================================

SELECT
    object_name,
    status
FROM user_objects
WHERE object_type = 'PROCEDURE'
  AND object_name IN (
      'PR_RECALCULATE_ALL_GPAS',
      'PR_COURSE_REPORT'
  )
ORDER BY object_name;
