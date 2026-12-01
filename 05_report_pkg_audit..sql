-- Assignment 6 
--Phase 4:report_pkg.audit_report
============================================================
-- Author : [kayitesi costah] | ID: [20251SEN112]
============================================================
CREATE OR REPLACE PACKAGE report_pkg AS
  FUNCTION  tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER;
  FUNCTION  tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER;
  PROCEDURE student_transcript(p_student_id IN NUMBER);
  PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);
  PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP));
END report_pkg;
/

  PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP));
END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg AS
  FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER IS
  BEGIN
    RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
  END tuition_for_credits;
 
  FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER IS
    v_credits NUMBER;
  BEGIN
    SELECT NVL(SUM(c.credits), 0) INTO v_credits
    FROM   enrollments e
    JOIN   courses c ON c.course_id = e.course_id
    WHERE  e.student_id = p_student_id
    AND    e.status = reg_constants_pkg.c_enrollment_active;
    RETURN tuition_for_credits(v_credits);
  END tuition_for_student;
  
  PROCEDURE student_transcript(p_student_id IN NUMBER) IS
    CURSOR c_enr(p_id NUMBER) IS
      SELECT c.course_code, c.course_name, c.credits, e.score, e.grade
      FROM   enrollments e
      JOIN   courses c ON c.course_id = e.course_id
      WHERE  e.student_id = p_id
      ORDER  BY c.course_code;
    v_gpa     students.gpa%TYPE;
    v_credits NUMBER;
  BEGIN
    SELECT gpa INTO v_gpa FROM students WHERE student_id = p_student_id;
    DBMS_OUTPUT.PUT_LINE('Transcript: ' || reg_util_pkg.student_name(p_student_id));
    FOR r IN c_enr(p_student_id) LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(r.course_code, 8) || ' | ' || RPAD(r.course_name, 30)
        || ' | ' || r.credits || ' cr | ' || NVL(TO_CHAR(r.score), 'Not graded')
        || ' | ' || NVL(r.grade, '-'));
    END LOOP;
    SELECT NVL(SUM(c.credits), 0) INTO v_credits
    FROM   enrollments e
    JOIN   courses c ON c.course_id = e.course_id
    WHERE  e.student_id = p_student_id
    AND    e.status = reg_constants_pkg.c_enrollment_active;
    DBMS_OUTPUT.PUT_LINE('GPA: ' || v_gpa || ' | Credits: ' || v_credits
      || ' | Tuition: ' || reg_util_pkg.format_rwf(tuition_for_student(p_student_id)));
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      DBMS_OUTPUT.PUT_LINE('Student ' || p_student_id || ' not found');
  END student_transcript;
  
  PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) IS
    CURSOR c_courses IS
      SELECT c.course_id, c.course_code, c.course_name
      FROM   courses c
      WHERE  p_department IS NULL
      OR     UPPER(c.department) = UPPER(TRIM(p_department))
      ORDER  BY c.course_code;
    CURSOR c_enr(p_course_id NUMBER) IS
      SELECT score FROM enrollments WHERE course_id = p_course_id;
    r_course   c_courses%ROWTYPE;
    v_grade    VARCHAR2(2);
    v_a        PLS_INTEGER;
    v_b        PLS_INTEGER;
    v_c        PLS_INTEGER;
    v_d        PLS_INTEGER;
    v_f        PLS_INTEGER;
    v_ungraded PLS_INTEGER;
  BEGIN
    OPEN c_courses;
    LOOP
      FETCH c_courses INTO r_course;
      EXIT WHEN c_courses%NOTFOUND;
      v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0; v_ungraded := 0;
      FOR r_enr IN c_enr(r_course.course_id) LOOP
        v_grade := reg_util_pkg.letter_grade(r_enr.score);
        IF v_grade IS NULL THEN v_ungraded := v_ungraded + 1;
        ELSIF v_grade = 'A' THEN v_a := v_a + 1;
        ELSIF v_grade = 'B' THEN v_b := v_b + 1;
        ELSIF v_grade = 'C' THEN v_c := v_c + 1;
        ELSIF v_grade = 'D' THEN v_d := v_d + 1;
        ELSE v_f := v_f + 1;
        END IF;
      END LOOP;
      DBMS_OUTPUT.PUT_LINE(RPAD(r_course.course_code, 8) || ' | ' || RPAD(r_course.course_name, 30)
        || ' | seats left ' || reg_util_pkg.seats_left(r_course.course_id)
        || ' | A=' || v_a || ' B=' || v_b || ' C=' || v_c || ' D=' || v_d || ' F=' || v_f
        || ' ungraded=' || v_ungraded);
    END LOOP;
    CLOSE c_courses;
  END course_report;
END report_pkg;
/
SHOW ERRORS


  PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)) IS
    CURSOR c_enr IS
      SELECT enrollment_id, MAX(student_id) AS student_id, MAX(course_id) AS course_id
      FROM   enrollment_audit
      WHERE  changed_at >= p_since
      GROUP  BY enrollment_id
      ORDER  BY enrollment_id;

    CURSOR c_aud(p_enrollment_id NUMBER) IS
      SELECT audit_id, action, old_status, new_status, old_score, new_score,
             old_grade, new_grade, changed_by, changed_at
      FROM   enrollment_audit
      WHERE  enrollment_id = p_enrollment_id
      AND    changed_at >= p_since
      ORDER  BY changed_at, audit_id;

    r_enr     c_enr%ROWTYPE;
    v_name    VARCHAR2(100);
    v_code    courses.course_code%TYPE;
    v_ins     PLS_INTEGER := 0;
    v_upd     PLS_INTEGER := 0;
    v_del     PLS_INTEGER := 0;
  BEGIN
    OPEN c_enr;
    LOOP
      FETCH c_enr INTO r_enr;
      EXIT WHEN c_enr%NOTFOUND;

      BEGIN
        SELECT first_name || ' ' || last_name INTO v_name
        FROM   students WHERE student_id = r_enr.student_id;
      EXCEPTION WHEN NO_DATA_FOUND THEN v_name := '(unknown student)';
      END;
      BEGIN
        SELECT course_code INTO v_code
        FROM   courses WHERE course_id = r_enr.course_id;
      EXCEPTION WHEN NO_DATA_FOUND THEN v_code := '(unknown course)';
      END;

      DBMS_OUTPUT.PUT_LINE('Enrollment ' || r_enr.enrollment_id || ' | ' || v_name || ' | ' || v_code);

      FOR a IN c_aud(r_enr.enrollment_id) LOOP
        DBMS_OUTPUT.PUT_LINE('  ' || a.action
          || ' | status ' || NVL(a.old_status, '-') || ' -> ' || NVL(a.new_status, '-')
          || ' | score '  || NVL(TO_CHAR(a.old_score), '-') || ' -> ' || NVL(TO_CHAR(a.new_score), '-')
          || ' | grade '  || NVL(a.old_grade, '-') || ' -> ' || NVL(a.new_grade, '-')
          || ' | by ' || a.changed_by || ' at ' || TO_CHAR(a.changed_at, 'HH24:MI:SS'));
        v_ins := v_ins + CASE a.action WHEN 'I' THEN 1 ELSE 0 END;
        v_upd := v_upd + CASE a.action WHEN 'U' THEN 1 ELSE 0 END;
        v_del := v_del + CASE a.action WHEN 'D' THEN 1 ELSE 0 END;
      END LOOP;
    END LOOP;
    CLOSE c_enr;

    DBMS_OUTPUT.PUT_LINE('Total: inserts=' || v_ins || ', updates=' || v_upd || ', deletes=' || v_del);
  END audit_report;
END report_pkg;
/

SHOW ERRORS