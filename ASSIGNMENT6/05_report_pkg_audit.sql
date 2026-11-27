-- ==========================================
-- package : report_pkg
-- Author:UMUTONIWASE Sonia | Id:20251IMA013
-- ==========================================
CREATE OR REPLACE PACKAGE BODY report_pkg AS

    FUNCTION active_credits(p_student_id NUMBER)
    RETURN NUMBER
    IS
        v_credits NUMBER;
    BEGIN
        SELECT NVL(SUM(c.credits), 0)
        INTO v_credits
        FROM enrollments e
        JOIN courses c ON e.course_id = c.course_id
        WHERE e.student_id = p_student_id
          AND e.status = reg_constants_pkg.c_enrollment_active;

        RETURN v_credits;
    END active_credits;


    FUNCTION tuition_for_credits(p_credits NUMBER)
    RETURN NUMBER
    IS
    BEGIN
        RETURN p_credits * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;


    FUNCTION tuition_for_student(p_student_id NUMBER)
    RETURN NUMBER
    IS
    BEGIN
        RETURN tuition_for_credits(active_credits(p_student_id));
    END tuition_for_student;


    PROCEDURE student_transcript(p_student_id NUMBER)
    IS
        v_gpa students.gpa%TYPE;
    BEGIN
        SELECT gpa
        INTO v_gpa
        FROM students
        WHERE student_id = p_student_id;

        DBMS_OUTPUT.PUT_LINE('STUDENT TRANSCRIPT');
        DBMS_OUTPUT.PUT_LINE('Student ID: ' || p_student_id);

        FOR r IN (
            SELECT c.course_code, c.course_name, c.credits,
                   e.score, e.grade
            FROM enrollments e
            JOIN courses c ON e.course_id = c.course_id
            WHERE e.student_id = p_student_id
            ORDER BY c.course_code
        )
        LOOP
            DBMS_OUTPUT.PUT_LINE(
                r.course_code || ' - ' || r.course_name ||
                ' | Credits: ' || r.credits ||
                ' | Score: ' || NVL(TO_CHAR(r.score), 'N/A') ||
                ' | Grade: ' || NVL(r.grade, 'N/A')
            );
        END LOOP;

        DBMS_OUTPUT.PUT_LINE('GPA: ' || v_gpa);
        DBMS_OUTPUT.PUT_LINE('Active Credits: ' || active_credits(p_student_id));
        DBMS_OUTPUT.PUT_LINE('Tuition: ' || tuition_for_student(p_student_id));
    END student_transcript;


    PROCEDURE course_report(p_department VARCHAR2 DEFAULT NULL)
    IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('COURSE REPORT');

        FOR r IN (
            SELECT c.course_code, c.course_name, c.max_students,
                   COUNT(CASE WHEN e.grade = 'A' THEN 1 END) AS grade_a,
                   COUNT(CASE WHEN e.grade = 'B' THEN 1 END) AS grade_b,
                   COUNT(CASE WHEN e.grade = 'C' THEN 1 END) AS grade_c,
                   COUNT(CASE WHEN e.grade = 'D' THEN 1 END) AS grade_d,
                   COUNT(CASE WHEN e.grade = 'F' THEN 1 END) AS grade_f,
                   COUNT(CASE WHEN e.grade IS NULL THEN 1 END) AS ungraded,
                   COUNT(CASE WHEN e.status = reg_constants_pkg.c_enrollment_active THEN 1 END) AS active_count
            FROM courses c
            LEFT JOIN enrollments e ON c.course_id = e.course_id
            WHERE p_department IS NULL
               OR c.department = p_department
            GROUP BY c.course_code, c.course_name, c.max_students
            ORDER BY c.course_code
        )
        LOOP
            DBMS_OUTPUT.PUT_LINE(
                r.course_code || ' - ' || r.course_name ||
                ' | A: ' || r.grade_a ||
                ' | B: ' || r.grade_b ||
                ' | C: ' || r.grade_c ||
                ' | D: ' || r.grade_d ||
                ' | F: ' || r.grade_f ||
                ' | Ungraded: ' || r.ungraded ||
                ' | Seats left: ' || (r.max_students - r.active_count)
            );
        END LOOP;
    END course_report;


    PROCEDURE audit_report(p_since TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP))
    IS
        v_inserts NUMBER := 0;
        v_updates NUMBER := 0;
        v_deletes NUMBER := 0;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT AUDIT REPORT');

        FOR r IN (
            SELECT a.audit_id, a.enrollment_id, a.student_id,
                   s.first_name || ' ' || s.last_name AS student_name,
                   c.course_code, a.action,
                   a.old_score, a.new_score,
                   a.old_grade, a.new_grade,
                   a.changed_by, a.changed_at
            FROM enrollment_audit a
            LEFT JOIN students s ON a.student_id = s.student_id
            LEFT JOIN courses c ON a.course_id = c.course_id
            WHERE a.changed_at >= p_since
            ORDER BY a.changed_at
        )
        LOOP
            DBMS_OUTPUT.PUT_LINE(
                'Audit ID: ' || r.audit_id ||
                ' | Enrollment: ' || r.enrollment_id ||
                ' | Student: ' || r.student_name ||
                ' | Course: ' || r.course_code ||
                ' | Action: ' || r.action ||
                ' | Score: ' || NVL(TO_CHAR(r.old_score), 'N/A') ||
                ' -> ' || NVL(TO_CHAR(r.new_score), 'N/A') ||
                ' | Grade: ' || NVL(r.old_grade, 'N/A') ||
                ' -> ' || NVL(r.new_grade, 'N/A') ||
                ' | User: ' || r.changed_by ||
                ' | Time: ' || TO_CHAR(r.changed_at, 'YYYY-MM-DD HH24:MI:SS')
            );

            IF r.action = 'I' THEN
                v_inserts := v_inserts + 1;
            ELSIF r.action = 'U' THEN
                v_updates := v_updates + 1;
            ELSIF r.action = 'D' THEN
                v_deletes := v_deletes + 1;
            END IF;
        END LOOP;

        DBMS_OUTPUT.PUT_LINE('TOTAL INSERTS: ' || v_inserts);
        DBMS_OUTPUT.PUT_LINE('TOTAL UPDATES: ' || v_updates);
        DBMS_OUTPUT.PUT_LINE('TOTAL DELETES: ' || v_deletes);
    END audit_report;

END report_pkg;
/

---In this phase, I updated the REPORT_PKG package by adding the audit_report procedure while keeping the existing functions and procedures.

The package calculates tuition based on course credits, calculates tuition for individual students, displays student transcripts, and generates course reports.

I also added the audit_report procedure, which displays enrollment changes recorded in the ENROLLMENT_AUDIT table. It shows the enrollment ID, student name, course code, old and new scores, old and new grades, the user who made the change, and the time of the change.

At the end, it counts the number of insertions, updates, and deletions recorded during the selected period.

Finally, I included a test to check whether the package is valid and to display the audit report.