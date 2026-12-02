
CREATE OR REPLACE PACKAGE report_pkg AS
    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER;
    FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER;
    PROCEDURE student_transcript(p_student_id IN NUMBER);
    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);
END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg AS
    /*
    Purpose: Calculate tuition from credit count using rate constant (R10)
    Parameters: p_credits IN NUMBER
    Rules: R9, R10
    */
    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER IS
    BEGIN
        IF p_credits IS NULL OR p_credits <= 0 THEN
            RETURN 0;
        END IF;
        RETURN p_credits * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;

    /*
    Purpose: Calculate active enrollment tuition for a student (R10)
    Parameters: p_student_id IN NUMBER
    Rules: R9, R10
    */
    FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER IS
        v_credits NUMBER;
    BEGIN
        SELECT NVL(SUM(c.credits), 0)
        INTO v_credits
        FROM enrollments e
        JOIN courses c ON c.course_id = e.course_id
        WHERE e.student_id = p_student_id
          AND e.status = reg_constants_pkg.c_status_active;

        RETURN tuition_for_credits(v_credits);
    END tuition_for_student;

    /*
    Purpose: Print student transcript, GPA, credits, and tuition
    Parameters: p_student_id IN NUMBER
    Rules: R6, R9, R10
    */
    PROCEDURE student_transcript(p_student_id IN NUMBER) IS
        v_name         VARCHAR2(200);
        v_gpa          students.gpa%TYPE;
        v_tot_credits  NUMBER := 0;
        v_tuition      NUMBER;
    BEGIN
        SELECT gpa INTO v_gpa
        FROM students
        WHERE student_id = p_student_id;

        v_name := reg_util_pkg.student_name(p_student_id);
        DBMS_OUTPUT.PUT_LINE('Transcript for ' || v_name || ' (ID: ' || p_student_id || ')');

        FOR rec IN (
            SELECT c.course_code, c.course_name, c.credits, e.score
            FROM enrollments e
            JOIN courses c ON c.course_id = e.course_id
            WHERE e.student_id = p_student_id
            ORDER BY c.course_code
        ) LOOP
            IF rec.score IS NULL THEN
                DBMS_OUTPUT.PUT_LINE(
                    rec.course_code || ' | ' || rec.course_name || ' | ' ||
                    rec.credits || ' cr | Not graded | -'
                );
            ELSE
                v_tot_credits := v_tot_credits + NVL(rec.credits, 0);
                DBMS_OUTPUT.PUT_LINE(
                    rec.course_code || ' | ' || rec.course_name || ' | ' ||
                    rec.credits || ' cr | ' || rec.score || ' | ' ||
                    reg_util_pkg.letter_grade(rec.score)
                );
            END IF;
        END LOOP;

        v_tuition := tuition_for_student(p_student_id);
        DBMS_OUTPUT.PUT_LINE('GPA: ' || TO_CHAR(NVL(v_gpa, 0), 'FM990.00'));
        DBMS_OUTPUT.PUT_LINE('Total credits: ' || v_tot_credits);
        DBMS_OUTPUT.PUT_LINE('Tuition: ' || reg_util_pkg.format_rwf(v_tuition));
    END student_transcript;

    /*
    Purpose: Print course report with remaining seats and grade distribution
    Parameters: p_department IN VARCHAR2 DEFAULT NULL
    Rules: R3, R6, R9
    */
    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) IS
        CURSOR c_courses IS
            SELECT c.course_id, c.course_code, c.course_name, d.department_name
            FROM courses c
            JOIN departments d ON d.department_id = c.department_id
            WHERE p_department IS NULL
               OR UPPER(d.department_name) LIKE '%' || UPPER(p_department) || '%'
            ORDER BY c.course_code;

        CURSOR c_enrollments(cp_course_id NUMBER) IS
            SELECT score
            FROM enrollments
            WHERE course_id = cp_course_id;

        v_course_row c_courses%ROWTYPE;
        v_score      enrollments.score%TYPE;
        v_grade      VARCHAR2(5);
        v_a          NUMBER;
        v_b          NUMBER;
        v_c          NUMBER;
        v_d          NUMBER;
        v_f          NUMBER;
        v_ungraded   NUMBER;
    BEGIN
        OPEN c_courses;
        LOOP
            FETCH c_courses INTO v_course_row;
            EXIT WHEN c_courses%NOTFOUND;

            v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0; v_ungraded := 0;

            OPEN c_enrollments(v_course_row.course_id);
            LOOP
                FETCH c_enrollments INTO v_score;
                EXIT WHEN c_enrollments%NOTFOUND;

                IF v_score IS NULL THEN
                    v_ungraded := v_ungraded + 1;
                ELSE
                    v_grade := reg_util_pkg.letter_grade(v_score);
                    CASE v_grade
                        WHEN 'A' THEN v_a := v_a + 1;
                        WHEN 'B' THEN v_b := v_b + 1;
                        WHEN 'C' THEN v_c := v_c + 1;
                        WHEN 'D' THEN v_d := v_d + 1;
                        ELSE v_f := v_f + 1;
                    END CASE;
                END IF;
            END LOOP;
            CLOSE c_enrollments;

            DBMS_OUTPUT.PUT_LINE(
                v_course_row.course_code || ' (' || v_course_row.department_name || ') | ' ||
                'Seats left: ' || reg_util_pkg.seats_left(v_course_row.course_id) || ' | ' ||
                'A=' || v_a || ', B=' || v_b || ', C=' || v_c ||
                ', D=' || v_d || ', F=' || v_f || ', Ungraded=' || v_ungraded
            );
        END LOOP;
        CLOSE c_courses;
    END course_report;
END report_pkg;
/

-- Compare tuition_for_student for students 1001 to 1010
SELECT
    student_id,
    reg_util_pkg.student_name(student_id) AS full_name,
    report_pkg.tuition_for_student(student_id) AS tuition_from_pkg
FROM students
WHERE student_id BETWEEN 1001 AND 1010
ORDER BY student_id;
/