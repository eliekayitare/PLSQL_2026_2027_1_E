-- Q0.1: Create REGISTRAR_LOG table and sequence
-- create registrar_log table
create table registrar_log (
    log_id number primary key,
    action varchar2(30) not null,
    student_id number,
    course_id number,
    details varchar2(400),
    logged_by varchar2(30) default user,
    logged_at date default sysdate,

    constraint chk_registrar_log_action
    check (
        action in (
            'ENROLL',
            'ENROLL_REJECTED',
            'SCORE',
            'SCORE_REJECTED',
            'GPA_UPDATE'
        )
    )
);

-- create registrar_log sequence

create sequence registrar_log_seq
start with 1
increment by 1;