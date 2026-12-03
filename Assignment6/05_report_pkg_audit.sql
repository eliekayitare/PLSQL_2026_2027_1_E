-- ===========================================
-- ASSIGNMENT : 6
-- FILE : 05_report_pkg_audit.sql
-- PHASE : 4 - AUDIT REPORTING PACKAGE
-- Author : Timee Niwe | ID: 20251SEN047
-- ===========================================


-- ===========================================
-- PACKAGE : report_pkg
-- Purpose : Tuition, transcript, course and audit reports
-- ===========================================

CREATE OR REPLACE PACKAGE report_pkg AS

    FUNCTION tuition_for_student(
        p_student_id IN NUMBER
    ) RETURN NUMBER;

    FUNCTION tuition_for_credits(
        p_credits IN NUMBER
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

-- ===========================================
-- PACKAGE BODY : report_pkg
-- ===========================================

CREATE OR REPLACE PACKAGE BODY report_pkg AS


    -- ===========================================
    -- FUNCTION : tuition_for_credits
    -- Purpose : Calculate tuition using credits
    -- ===========================================

    FUNCTION tuition_for_credits(
        p_credits IN NUMBER
    ) RETURN NUMBER
    IS
    BEGIN
        RETURN NVL(p_credits, 0) *
               reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;


    -- ===========================================
    -- FUNCTION : tuition_for_student
    -- Purpose : Calculate tuition for active courses
    -- ===========================================

    FUNCTION tuition_for_student(
        p_student_id IN NUMBER
    ) RETURN NUMBER
    IS
        v_total_credits NUMBER;
    BEGIN
        SELECT NVL(SUM(c.credits), 0)
        INTO v_total_credits
        FROM enrollments e
        JOIN courses c
            ON e.course_id = c.course_id
        WHERE e.student_id = p_student_id
          AND e.status = reg_constants_pkg.c_enrollment_active;

        RETURN tuition_for_credits(v_total_credits);
    END tuition_for_student;


    -- ===========================================
    -- PROCEDURE : student_transcript
    -- Purpose : Display student's academic transcript
    -- ===========================================

    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    )
    IS
        v_student_name VARCHAR2(200);
        v_student_gpa NUMBER;
        v_total_credits NUMBER := 0;
        v_tuition NUMBER;

        CURSOR c_transcript IS
            SELECT
                c.course_code,
                c.course_name,
                c.credits,
                e.score,
                e.grade,
                e.status
            FROM enrollments e
            JOIN courses c
                ON e.course_id = c.course_id
            WHERE e.student_id = p_student_id
            ORDER BY c.course_code;

    BEGIN
        SELECT reg_util_pkg.student_name(p_student_id), gpa
        INTO v_student_name, v_student_gpa
        FROM students
        WHERE student_id = p_student_id;

        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('STUDENT ACADEMIC TRANSCRIPT');
        DBMS_OUTPUT.PUT_LINE('========================================');

        DBMS_OUTPUT.PUT_LINE('Student ID: ' || p_student_id);
        DBMS_OUTPUT.PUT_LINE('Student Name: ' || v_student_name);

        DBMS_OUTPUT.PUT_LINE('----------------------------------------');

        FOR r IN c_transcript LOOP

            DBMS_OUTPUT.PUT_LINE(
                'Course: ' || r.course_code || ' - ' || r.course_name
            );

            DBMS_OUTPUT.PUT_LINE('Credits: ' || r.credits);

            IF r.score IS NULL THEN
                DBMS_OUTPUT.PUT_LINE('Score: Not graded');
                DBMS_OUTPUT.PUT_LINE('Grade: Not graded');
            ELSE
                DBMS_OUTPUT.PUT_LINE('Score: ' || TO_CHAR(r.score));
                DBMS_OUTPUT.PUT_LINE(
                    'Grade: ' || reg_util_pkg.letter_grade(r.score)
                );
            END IF;

            DBMS_OUTPUT.PUT_LINE('Status: ' || r.status);
            DBMS_OUTPUT.PUT_LINE('----------------------------------------');

            IF r.status = reg_constants_pkg.c_enrollment_active THEN
                v_total_credits := v_total_credits + r.credits;
            END IF;

        END LOOP;

        v_tuition := tuition_for_credits(v_total_credits);

        DBMS_OUTPUT.PUT_LINE('Total Credits: ' || v_total_credits);
        DBMS_OUTPUT.PUT_LINE('Current GPA: ' || TO_CHAR(v_student_gpa));
        DBMS_OUTPUT.PUT_LINE(
            'Tuition: ' || reg_util_pkg.format_rwf(v_tuition)
        );

        DBMS_OUTPUT.PUT_LINE('========================================');

    END student_transcript;


    -- ===========================================
    -- PROCEDURE : course_report
    -- Purpose : Display course and grade reports
    -- ===========================================

    PROCEDURE course_report(
        p_department IN VARCHAR2 DEFAULT NULL
    )
    IS

        CURSOR c_courses IS
            SELECT
                course_id,
                course_code,
                course_name,
                credits,
                max_students,
                department
            FROM courses
            WHERE p_department IS NULL
               OR UPPER(department) = UPPER(TRIM(p_department))
            ORDER BY course_code;

        CURSOR c_enrollments(
            p_course_id NUMBER
        ) IS
            SELECT score
            FROM enrollments
            WHERE course_id = p_course_id;

        v_course c_courses%ROWTYPE;

        v_grade_a NUMBER;
        v_grade_b NUMBER;
        v_grade_c NUMBER;
        v_grade_d NUMBER;
        v_grade_f NUMBER;
        v_ungraded NUMBER;
        v_seats_left NUMBER;

    BEGIN
        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('COURSE REGISTRATION REPORT');
        DBMS_OUTPUT.PUT_LINE('========================================');

        OPEN c_courses;

        LOOP
            FETCH c_courses INTO v_course;
            EXIT WHEN c_courses%NOTFOUND;

            v_grade_a := 0;
            v_grade_b := 0;
            v_grade_c := 0;
            v_grade_d := 0;
            v_grade_f := 0;
            v_ungraded := 0;

            v_seats_left :=
                reg_util_pkg.seats_left(v_course.course_id);

            DBMS_OUTPUT.PUT_LINE('----------------------------------------');
            DBMS_OUTPUT.PUT_LINE('Course Code: ' || v_course.course_code);
            DBMS_OUTPUT.PUT_LINE('Course Name: ' || v_course.course_name);
            DBMS_OUTPUT.PUT_LINE('Department: ' || v_course.department);
            DBMS_OUTPUT.PUT_LINE('Credits: ' || v_course.credits);
            DBMS_OUTPUT.PUT_LINE('Available Seats: ' || v_seats_left);

            FOR r IN c_enrollments(v_course.course_id) LOOP

                IF r.score IS NULL THEN
                    v_ungraded := v_ungraded + 1;
                ELSE
                    CASE reg_util_pkg.letter_grade(r.score)
                        WHEN 'A' THEN v_grade_a := v_grade_a + 1;
                        WHEN 'B' THEN v_grade_b := v_grade_b + 1;
                        WHEN 'C' THEN v_grade_c := v_grade_c + 1;
                        WHEN 'D' THEN v_grade_d := v_grade_d + 1;
                        WHEN 'F' THEN v_grade_f := v_grade_f + 1;
                    END CASE;
                END IF;

            END LOOP;

            DBMS_OUTPUT.PUT_LINE('GRADE DISTRIBUTION');
            DBMS_OUTPUT.PUT_LINE('A: ' || v_grade_a);
            DBMS_OUTPUT.PUT_LINE('B: ' || v_grade_b);
            DBMS_OUTPUT.PUT_LINE('C: ' || v_grade_c);
            DBMS_OUTPUT.PUT_LINE('D: ' || v_grade_d);
            DBMS_OUTPUT.PUT_LINE('F: ' || v_grade_f);
            DBMS_OUTPUT.PUT_LINE('Ungraded: ' || v_ungraded);

        END LOOP;

        CLOSE c_courses;

        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('END OF COURSE REPORT');
        DBMS_OUTPUT.PUT_LINE('========================================');

    EXCEPTION
        WHEN OTHERS THEN
            IF c_courses%ISOPEN THEN
                CLOSE c_courses;
            END IF;
            RAISE;

    END course_report;


    -- ===========================================
    -- PROCEDURE : audit_report
    -- Purpose : Display enrollment audit history
    -- Design : Explicit outer cursor and parameterized inner cursor
    -- ===========================================

    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    )
    IS

        CURSOR c_enrollments IS
            SELECT DISTINCT
                enrollment_id,
                student_id,
                course_id
            FROM enrollment_audit
            WHERE changed_at >= p_since
            ORDER BY enrollment_id;

        CURSOR c_audit(
            p_enrollment_id NUMBER
        ) IS
            SELECT
                action,
                old_status,
                new_status,
                old_score,
                new_score,
                old_grade,
                new_grade,
                changed_by,
                changed_at
            FROM enrollment_audit
            WHERE enrollment_id = p_enrollment_id
              AND changed_at >= p_since
            ORDER BY changed_at, audit_id;

        v_enrollment_id NUMBER;
        v_student_id NUMBER;
        v_course_id NUMBER;
        v_student_name VARCHAR2(200);
        v_course_code courses.course_code%TYPE;

        v_insert_count NUMBER := 0;
        v_update_count NUMBER := 0;
        v_delete_count NUMBER := 0;

    BEGIN

        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT AUDIT REPORT');
        DBMS_OUTPUT.PUT_LINE('========================================');

        DBMS_OUTPUT.PUT_LINE(
            'Audit period starts: ' ||
            TO_CHAR(p_since, 'DD-MON-YYYY HH24:MI:SS')
        );

        OPEN c_enrollments;

        LOOP

            FETCH c_enrollments
            INTO v_enrollment_id, v_student_id, v_course_id;

            EXIT WHEN c_enrollments%NOTFOUND;

            SELECT reg_util_pkg.student_name(v_student_id)
            INTO v_student_name
            FROM dual;

            SELECT course_code
            INTO v_course_code
            FROM courses
            WHERE course_id = v_course_id;

            DBMS_OUTPUT.PUT_LINE('----------------------------------------');
            DBMS_OUTPUT.PUT_LINE('Enrollment ID: ' || v_enrollment_id);
            DBMS_OUTPUT.PUT_LINE('Student: ' || v_student_name);
            DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_code);

            FOR r IN c_audit(v_enrollment_id) LOOP

                DBMS_OUTPUT.PUT_LINE(
                    'Action: ' || r.action ||
                    ' | User: ' || r.changed_by
                );

                DBMS_OUTPUT.PUT_LINE(
                    'Time: ' ||
                    TO_CHAR(r.changed_at, 'DD-MON-YYYY HH24:MI:SS')
                );

                DBMS_OUTPUT.PUT_LINE(
                    'Status: ' || NVL(r.old_status, 'NULL') ||
                    ' -> ' || NVL(r.new_status, 'NULL')
                );

                DBMS_OUTPUT.PUT_LINE(
                    'Score: ' || NVL(TO_CHAR(r.old_score), 'NULL') ||
                    ' -> ' || NVL(TO_CHAR(r.new_score), 'NULL')
                );

                DBMS_OUTPUT.PUT_LINE(
                    'Grade: ' || NVL(r.old_grade, 'NULL') ||
                    ' -> ' || NVL(r.new_grade, 'NULL')
                );

                CASE r.action
                    WHEN 'I' THEN
                        v_insert_count := v_insert_count + 1;
                    WHEN 'U' THEN
                        v_update_count := v_update_count + 1;
                    WHEN 'D' THEN
                        v_delete_count := v_delete_count + 1;
                END CASE;

            END LOOP;

        END LOOP;

        CLOSE c_enrollments;

        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('AUDIT SUMMARY');
        DBMS_OUTPUT.PUT_LINE('INSERT operations: ' || v_insert_count);
        DBMS_OUTPUT.PUT_LINE('UPDATE operations: ' || v_update_count);
        DBMS_OUTPUT.PUT_LINE('DELETE operations: ' || v_delete_count);
        DBMS_OUTPUT.PUT_LINE('========================================');

    EXCEPTION
        WHEN OTHERS THEN
            IF c_enrollments%ISOPEN THEN
                CLOSE c_enrollments;
            END IF;
            RAISE;

    END audit_report;

END report_pkg;
/

-- ===========================================
-- END OF REPORT_PKG
-- ===========================================