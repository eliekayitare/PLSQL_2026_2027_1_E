SELECT
    s.student_id,
    reg_util_pkg.letter_grade(e.score) AS letter_grade,
    reg_util_pkg.round_score(e.score) AS rounded_score,
    reg_util_pkg.student_name(s.student_id) AS name_by_id,
    reg_util_pkg.student_name(
        s.first_name,
        s.last_name
    ) AS name_by_parts,
    reg_util_pkg.seats_left(c.course_id) AS seats_by_id,
    reg_util_pkg.seats_left(c.course_code) AS seats_by_code,
    reg_util_pkg.format_rwf(
        c.credits * 150000
    ) AS formatted_amount
FROM students s
JOIN enrollments e
    ON e.student_id = s.student_id
JOIN courses c
    ON c.course_id = e.course_id
WHERE ROWNUM <= 10
ORDER BY s.student_id;