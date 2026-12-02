SET SERVEROUTPUT ON;

CREATE OR REPLACE PACKAGE report_pkg AS

    FUNCTION tuition_for_student(
        p_student_id NUMBER
    ) RETURN NUMBER;

    FUNCTION tuition_for_credits(
        p_credits NUMBER
    ) RETURN NUMBER;

    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    );

    PROCEDURE course_report(
        p_department IN VARCHAR2 DEFAULT NULL
    );

    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    );

END report_pkg;
/


----------------------------------------------------------------
-- 2. PACKAGE BODY
----------------------------------------------------------------

CREATE OR REPLACE PACKAGE BODY report_pkg AS

    FUNCTION tuition_for_credits(
        p_credits NUMBER
    ) RETURN NUMBER
    IS
    BEGIN
        RETURN NVL(p_credits, 0)
               * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;

    FUNCTION tuition_for_student(
        p_student_id NUMBER
    ) RETURN NUMBER
    IS
        v_total_credits NUMBER;
    BEGIN
        SELECT NVL(SUM(c.credits), 0)
        INTO v_total_credits
        FROM enrollments e
        JOIN courses c
          ON c.course_id = e.course_id
        WHERE e.student_id = p_student_id
          AND UPPER(e.status) = 'ACTIVE';

        RETURN tuition_for_credits(v_total_credits);
    END tuition_for_student;


    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    )
    IS
        v_first_name    students.first_name%TYPE;
        v_last_name     students.last_name%TYPE;
        v_gpa           students.gpa%TYPE;
        v_total_credits NUMBER := 0;
        v_tuition       NUMBER := 0;
        v_found         BOOLEAN := TRUE;

        CURSOR c_transcript IS
            SELECT c.course_code,
                   c.course_name,
                   c.credits,
                   e.score,
                   e.grade
            FROM enrollments e
            JOIN courses c
              ON c.course_id = e.course_id
            WHERE e.student_id = p_student_id
            ORDER BY c.course_code;

    BEGIN
        BEGIN
            SELECT first_name, last_name, gpa
            INTO v_first_name, v_last_name, v_gpa
            FROM students
            WHERE student_id = p_student_id;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                v_found := FALSE;
        END;

        IF NOT v_found THEN
            DBMS_OUTPUT.PUT_LINE(
                'Student not found: ' || p_student_id
            );
            RETURN;
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            '========================================'
        );
        DBMS_OUTPUT.PUT_LINE(
            'TRANSCRIPT: ' || v_first_name || ' ' || v_last_name
        );
        DBMS_OUTPUT.PUT_LINE('Student ID: ' || p_student_id);
        DBMS_OUTPUT.PUT_LINE(
            '========================================'
        );

        DBMS_OUTPUT.PUT_LINE(
            'COURSE | NAME | CREDITS | SCORE | GRADE'
        );

        FOR r IN c_transcript LOOP
            DBMS_OUTPUT.PUT_LINE(
                r.course_code || ' | ' ||
                r.course_name || ' | ' ||
                r.credits || ' | ' ||
                CASE
                    WHEN r.score IS NULL THEN 'Not graded'
                    ELSE TO_CHAR(r.score)
                END || ' | ' ||
                CASE
                    WHEN r.score IS NULL THEN 'Not graded'
                    ELSE NVL(
                        r.grade,
                        reg_util_pkg.letter_grade(r.score)
                    )
                END
            );
        END LOOP;

        SELECT NVL(SUM(c.credits), 0)
        INTO v_total_credits
        FROM enrollments e
        JOIN courses c
          ON c.course_id = e.course_id
        WHERE e.student_id = p_student_id
          AND UPPER(e.status) = 'ACTIVE';

        v_tuition := tuition_for_student(p_student_id);

        DBMS_OUTPUT.PUT_LINE(
            '----------------------------------------'
        );
        DBMS_OUTPUT.PUT_LINE(
            'GPA: ' || NVL(TO_CHAR(v_gpa), 'N/A')
        );
        DBMS_OUTPUT.PUT_LINE(
            'Total active credits: ' || v_total_credits
        );
        DBMS_OUTPUT.PUT_LINE(
            'Tuition: ' || reg_util_pkg.format_rwf(v_tuition)
        );
        DBMS_OUTPUT.PUT_LINE(
            '========================================'
        );

    END student_transcript;


   
    PROCEDURE course_report(
        p_department IN VARCHAR2 DEFAULT NULL
    )
    IS
        CURSOR c_courses IS
            SELECT course_id,
                   course_code,
                   course_name,
                   department
            FROM courses
            WHERE p_department IS NULL
               OR UPPER(department) = UPPER(p_department)
            ORDER BY course_code;

        CURSOR c_enrollments(
            p_course_id NUMBER
        ) IS
            SELECT score
            FROM enrollments
            WHERE course_id = p_course_id
              AND score IS NOT NULL;

        v_course      c_courses%ROWTYPE;
        v_grade       VARCHAR2(10);
        v_a           PLS_INTEGER;
        v_b           PLS_INTEGER;
        v_c           PLS_INTEGER;
        v_d           PLS_INTEGER;
        v_f           PLS_INTEGER;
        v_seats_left  NUMBER;

    BEGIN
        DBMS_OUTPUT.PUT_LINE(
            '========================================'
        );
        DBMS_OUTPUT.PUT_LINE('COURSE REPORT');
        DBMS_OUTPUT.PUT_LINE(
            'Department: ' || NVL(p_department, 'ALL DEPARTMENTS')
        );
        DBMS_OUTPUT.PUT_LINE(
            '========================================'
        );

        OPEN c_courses;

        LOOP
            FETCH c_courses INTO v_course;
            EXIT WHEN c_courses%NOTFOUND;

            v_a := 0;
            v_b := 0;
            v_c := 0;
            v_d := 0;
            v_f := 0;

            v_seats_left :=
                reg_util_pkg.seats_left(v_course.course_id);

            DBMS_OUTPUT.PUT_LINE(' ');
            DBMS_OUTPUT.PUT_LINE(
                v_course.course_code || ' - ' ||
                v_course.course_name
            );
            DBMS_OUTPUT.PUT_LINE(
                'Department: ' || v_course.department
            );
            DBMS_OUTPUT.PUT_LINE(
                'Seats left: ' || v_seats_left
            );

            FOR r IN c_enrollments(v_course.course_id) LOOP
                v_grade := reg_util_pkg.letter_grade(r.score);

                CASE v_grade
                    WHEN 'A' THEN v_a := v_a + 1;
                    WHEN 'B' THEN v_b := v_b + 1;
                    WHEN 'C' THEN v_c := v_c + 1;
                    WHEN 'D' THEN v_d := v_d + 1;
                    ELSE v_f := v_f + 1;
                END CASE;
            END LOOP;

            DBMS_OUTPUT.PUT_LINE(
                'Grade distribution: A=' || v_a ||
                ', B=' || v_b ||
                ', C=' || v_c ||
                ', D=' || v_d ||
                ', F=' || v_f
            );
        END LOOP;

        CLOSE c_courses;

        DBMS_OUTPUT.PUT_LINE(' ');
        DBMS_OUTPUT.PUT_LINE('END OF COURSE REPORT');

    EXCEPTION
        WHEN OTHERS THEN
            IF c_courses%ISOPEN THEN
                CLOSE c_courses;
            END IF;
            RAISE;
    END course_report;



       PROCEDURE audit_report(
        p_since IN TIMESTAMP
    )
    IS
        -- Outer cursor: one row per distinct audited enrollment
        CURSOR c_enrollments IS
            SELECT DISTINCT
                   a.enrollment_id,
                   a.student_id,
                   a.course_id,
                   s.first_name,
                   s.last_name,
                   c.course_code
            FROM enrollment_audit a
            JOIN students s
              ON s.student_id = a.student_id
            JOIN courses c
              ON c.course_id = a.course_id
            WHERE a.changed_at >= p_since
            ORDER BY a.enrollment_id;

        -- Inner cursor: audit changes for one enrollment
        CURSOR c_audit(
            p_enrollment_id NUMBER
        ) IS
            SELECT action,
                   old_score,
                   new_score,
                   old_grade,
                   new_grade,
                   changed_by,
                   changed_at
            FROM enrollment_audit
            WHERE enrollment_id = p_enrollment_id
              AND changed_at >= p_since
            ORDER BY changed_at;

        v_enrollment c_enrollments%ROWTYPE;
        v_inserts    PLS_INTEGER := 0;
        v_updates    PLS_INTEGER := 0;
        v_deletes    PLS_INTEGER := 0;

    BEGIN
        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT AUDIT REPORT');
        DBMS_OUTPUT.PUT_LINE(
            'Since: ' || TO_CHAR(p_since, 'YYYY-MM-DD HH24:MI:SS')
        );
        DBMS_OUTPUT.PUT_LINE('========================================');

        -- Required explicit OPEN, FETCH, CLOSE
        OPEN c_enrollments;

        LOOP
            FETCH c_enrollments INTO v_enrollment;
            EXIT WHEN c_enrollments%NOTFOUND;

            DBMS_OUTPUT.PUT_LINE(
                'Enrollment ' || v_enrollment.enrollment_id ||
                ' | ' || v_enrollment.first_name ||
                ' ' || v_enrollment.last_name ||
                ' | ' || v_enrollment.course_code
            );

            -- Required parameterized cursor FOR loop
            FOR r IN c_audit(v_enrollment.enrollment_id) LOOP

                DBMS_OUTPUT.PUT_LINE(
                    r.action ||
                    ' | score ' ||
                    NVL(TO_CHAR(r.old_score), 'NULL') ||
                    ' -> ' ||
                    NVL(TO_CHAR(r.new_score), 'NULL') ||
                    ' | grade ' ||
                    NVL(r.old_grade, 'NULL') ||
                    ' -> ' ||
                    NVL(r.new_grade, 'NULL') ||
                    ' | by ' ||
                    NVL(r.changed_by, 'UNKNOWN') ||
                    ' at ' ||
                    TO_CHAR(r.changed_at, 'HH24:MI:SS')
                );

                -- Count actions using CASE inside the inner loop
                CASE UPPER(TRIM(r.action))
                    WHEN 'I' THEN
                        v_inserts := v_inserts + 1;
                    WHEN 'INSERT' THEN
                        v_inserts := v_inserts + 1;
                    WHEN 'U' THEN
                        v_updates := v_updates + 1;
                    WHEN 'UPDATE' THEN
                        v_updates := v_updates + 1;
                    WHEN 'D' THEN
                        v_deletes := v_deletes + 1;
                    WHEN 'DELETE' THEN
                        v_deletes := v_deletes + 1;
                    ELSE
                        NULL;
                END CASE;

            END LOOP;
        END LOOP;

        CLOSE c_enrollments;

        DBMS_OUTPUT.PUT_LINE(' ');
        DBMS_OUTPUT.PUT_LINE('INSERTS: ' || v_inserts);
        DBMS_OUTPUT.PUT_LINE('UPDATES: ' || v_updates);
        DBMS_OUTPUT.PUT_LINE('DELETES: ' || v_deletes);
        DBMS_OUTPUT.PUT_LINE('END OF AUDIT REPORT');

    EXCEPTION
        WHEN OTHERS THEN
            IF c_enrollments%ISOPEN THEN
                CLOSE c_enrollments;
            END IF;
            RAISE;
    END audit_report;

END report_pkg;
/


SHOW ERRORS PACKAGE report_pkg;
SHOW ERRORS PACKAGE BODY report_pkg;

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'REPORT_PKG'
ORDER BY object_type;
 