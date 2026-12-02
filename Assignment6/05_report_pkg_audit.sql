SET SERVEROUTPUT ON;

CREATE OR REPLACE PACKAGE report_pkg AS
    FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER;
    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER;
    PROCEDURE student_transcript(p_student_id IN NUMBER);
    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);
    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    );
END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg AS

    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER IS
    BEGIN
        RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;

    FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER IS
        v_total_credits NUMBER;
    BEGIN
        SELECT NVL(SUM(c.credits), 0)
        INTO v_total_credits
        FROM enrollments e
        JOIN courses c
            ON c.course_id = e.course_id
        WHERE e.student_id = p_student_id
          AND e.status = reg_constants_pkg.c_active_status;

        RETURN tuition_for_credits(v_total_credits);
    END tuition_for_student;

    PROCEDURE student_transcript(p_student_id IN NUMBER) IS
        v_student_name VARCHAR2(200);
        v_gpa students.gpa%TYPE;
        v_total_credits NUMBER := 0;
        v_tuition NUMBER;
    BEGIN
        BEGIN
            SELECT first_name || ' ' || last_name, gpa
            INTO v_student_name, v_gpa
            FROM students
            WHERE student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                DBMS_OUTPUT.PUT_LINE('Student not found.');
                RETURN;
        END;

        DBMS_OUTPUT.PUT_LINE('Transcript: ' || v_student_name);
        DBMS_OUTPUT.PUT_LINE('----------------------------------------');

        FOR r IN (
            SELECT
                c.course_code,
                c.course_name,
                c.credits,
                e.score,
                NVL(e.grade, reg_util_pkg.letter_grade(e.score)) AS grade
            FROM enrollments e
            JOIN courses c
                ON c.course_id = e.course_id
            WHERE e.student_id = p_student_id
            ORDER BY c.course_code
        ) LOOP
            v_total_credits := v_total_credits + r.credits;

            DBMS_OUTPUT.PUT_LINE(
                r.course_code || ' | ' ||
                r.course_name || ' | Credits: ' ||
                r.credits || ' | Score: ' ||
                NVL(TO_CHAR(r.score), 'Not graded') ||
                ' | Grade: ' ||
                NVL(r.grade, 'Not graded')
            );
        END LOOP;

        v_tuition := tuition_for_credits(v_total_credits);

        DBMS_OUTPUT.PUT_LINE('----------------------------------------');
        DBMS_OUTPUT.PUT_LINE('GPA: ' || NVL(TO_CHAR(v_gpa), 'Not available'));
        DBMS_OUTPUT.PUT_LINE('Total credits: ' || v_total_credits);
        DBMS_OUTPUT.PUT_LINE('Tuition: ' || reg_util_pkg.format_rwf(v_tuition));
    END student_transcript;

    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) IS
        CURSOR c_courses IS
            SELECT course_id, course_code, course_name, max_students
            FROM courses
            WHERE p_department IS NULL
               OR UPPER(department) = UPPER(p_department)
            ORDER BY course_code;

        CURSOR c_enrollments(p_course_id NUMBER) IS
            SELECT score
            FROM enrollments
            WHERE course_id = p_course_id
              AND status = reg_constants_pkg.c_active_status;

        v_course_id courses.course_id%TYPE;
        v_course_code courses.course_code%TYPE;
        v_course_name courses.course_name%TYPE;
        v_max_students courses.max_students%TYPE;
        v_score enrollments.score%TYPE;
        v_a NUMBER;
        v_b NUMBER;
        v_c NUMBER;
        v_d NUMBER;
        v_f NUMBER;
        v_ungraded NUMBER;
        v_seats NUMBER;
    BEGIN
        OPEN c_courses;

        LOOP
            FETCH c_courses
            INTO v_course_id, v_course_code, v_course_name, v_max_students;

            EXIT WHEN c_courses%NOTFOUND;

            v_a := 0;
            v_b := 0;
            v_c := 0;
            v_d := 0;
            v_f := 0;
            v_ungraded := 0;

            OPEN c_enrollments(v_course_id);

            LOOP
                FETCH c_enrollments INTO v_score;
                EXIT WHEN c_enrollments%NOTFOUND;

                IF v_score IS NULL THEN
                    v_ungraded := v_ungraded + 1;
                ELSE
                    CASE reg_util_pkg.letter_grade(v_score)
                        WHEN 'A' THEN v_a := v_a + 1;
                        WHEN 'B' THEN v_b := v_b + 1;
                        WHEN 'C' THEN v_c := v_c + 1;
                        WHEN 'D' THEN v_d := v_d + 1;
                        WHEN 'F' THEN v_f := v_f + 1;
                    END CASE;
                END IF;
            END LOOP;

            CLOSE c_enrollments;

            v_seats := reg_util_pkg.seats_left(v_course_id);

            DBMS_OUTPUT.PUT_LINE(
                v_course_code || ' | ' || v_course_name ||
                ' | Seats left: ' || NVL(TO_CHAR(v_seats), 'N/A') ||
                ' | A: ' || v_a ||
                ' | B: ' || v_b ||
                ' | C: ' || v_c ||
                ' | D: ' || v_d ||
                ' | F: ' || v_f ||
                ' | Ungraded: ' || v_ungraded
            );
        END LOOP;

        CLOSE c_courses;
    EXCEPTION
        WHEN OTHERS THEN
            IF c_enrollments%ISOPEN THEN
                CLOSE c_enrollments;
            END IF;
            IF c_courses%ISOPEN THEN
                CLOSE c_courses;
            END IF;
            RAISE;
    END course_report;

    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    ) IS
        CURSOR c_enrollments IS
            SELECT DISTINCT enrollment_id
            FROM enrollment_audit
            WHERE changed_at >= p_since
            ORDER BY enrollment_id;

        CURSOR c_audit_rows(p_enrollment_id NUMBER) IS
            SELECT
                action,
                old_status,
                new_status,
                old_score,
                new_score,
                old_grade,
                new_grade,
                changed_by,
                changed_at,
                student_id,
                course_id
            FROM enrollment_audit
            WHERE enrollment_id = p_enrollment_id
              AND changed_at >= p_since
            ORDER BY changed_at, audit_id;

        v_enrollment_id enrollment_audit.enrollment_id%TYPE;
        v_student_name VARCHAR2(200);
        v_course_code courses.course_code%TYPE;
        v_inserts NUMBER := 0;
        v_updates NUMBER := 0;
        v_deletes NUMBER := 0;
    BEGIN
        OPEN c_enrollments;

        LOOP
            FETCH c_enrollments INTO v_enrollment_id;
            EXIT WHEN c_enrollments%NOTFOUND;

            FOR r IN c_audit_rows(v_enrollment_id) LOOP
                SELECT first_name || ' ' || last_name
                INTO v_student_name
                FROM students
                WHERE student_id = r.student_id;

                SELECT course_code
                INTO v_course_code
                FROM courses
                WHERE course_id = r.course_id;

                IF r.action = 'I' THEN
                    v_inserts := v_inserts + 1;
                ELSIF r.action = 'U' THEN
                    v_updates := v_updates + 1;
                ELSIF r.action = 'D' THEN
                    v_deletes := v_deletes + 1;
                END IF;

                DBMS_OUTPUT.PUT_LINE(
                    'Enrollment ' || v_enrollment_id || ' | ' ||
                    v_student_name || ' | ' || v_course_code
                );

                DBMS_OUTPUT.PUT_LINE(
                    '  ' || r.action ||
                    ' | status ' || NVL(r.old_status, 'NULL') ||
                    ' -> ' || NVL(r.new_status, 'NULL') ||
                    ' | score ' || NVL(TO_CHAR(r.old_score), 'NULL') ||
                    ' -> ' || NVL(TO_CHAR(r.new_score), 'NULL') ||
                    ' | grade ' || NVL(r.old_grade, 'NULL') ||
                    ' -> ' || NVL(r.new_grade, 'NULL') ||
                    ' | by ' || r.changed_by ||
                    ' at ' || TO_CHAR(r.changed_at, 'HH24:MI:SS')
                );
            END LOOP;
        END LOOP;

        CLOSE c_enrollments;

        DBMS_OUTPUT.PUT_LINE('Audit totals:');
        DBMS_OUTPUT.PUT_LINE('Inserts: ' || v_inserts);
        DBMS_OUTPUT.PUT_LINE('Updates: ' || v_updates);
        DBMS_OUTPUT.PUT_LINE('Deletes: ' || v_deletes);
    EXCEPTION
        WHEN OTHERS THEN
            IF c_enrollments%ISOPEN THEN
                CLOSE c_enrollments;
            END IF;
            RAISE;
    END audit_report;

END report_pkg;
/

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'REPORT_PKG'
ORDER BY object_type;

BEGIN
    report_pkg.audit_report;
END;
/
