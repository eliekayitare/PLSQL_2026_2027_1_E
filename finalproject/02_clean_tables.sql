-- 02_clean_tables.sql
-- steps for creating clean tables

-- Step 1: ROLES
create table roles ( role_name varchar2(20) constraint pk_roles primary key, description varchar2(200));

-- Step 2: USERS
create table users (user_id number generated always as identity constraint pk_users primary key, username varchar2(50) constraint nn_users_username not null,
full_name varchar2(100), email varchar2(100) constraint uq_users_email unique,
role_name varchar2(20) constraint nn_users_role not null, status varchar2(10) default 'ACTIVE' constraint nn_users_status not null,
created_at date default sysdate, created_by number,
constraint uq_users_username unique (username), constraint fk_users_role foreign key (role_name) references roles(role_name),
constraint fk_users_created_by foreign key (created_by) references users(user_id), constraint chk_users_status check (status in ('ACTIVE', 'INACTIVE')));

-- Step 3: SETTINGS
create table settings (setting_name varchar2(50) constraint pk_settings primary key,
setting_value varchar2(100) constraint nn_settings_value not null, updated_by number,
updated_at date default sysdate,
constraint fk_settings_user foreign key (updated_by) references users(user_id));

-- Step 4: COURSES
create table courses (
code_module varchar2(10), code_presentation varchar2(10),
start_date date constraint nn_courses_start not null,
length_days number constraint nn_courses_length not null, lecturer_id number,
constraint pk_courses primary key (code_module, code_presentation),
constraint fk_courses_lecturer foreign key (lecturer_id) references users(user_id),
constraint chk_courses_length check (length_days > 0)
);

-- Step 5: STUDENTS
create table students ( id_student number constraint pk_students primary key,
gender char(1), region varchar2(50), highest_education varchar2(50),
imd_band varchar2(20), age_band varchar2(20), disability char(1),
 user_id number constraint uq_students_user unique,
constraint fk_students_user foreign key (user_id) references users(user_id),
constraint chk_students_gender check (gender in ('M', 'F')),
constraint chk_students_disability check (disability in ('Y', 'N')));

-- Step 6: REGISTRATION
create table registration (
 registration_id number generated always as identity constraint pk_registration primary key, id_student number constraint nn_reg_student not null,
code_module varchar2(10) constraint nn_reg_module not null, code_presentation varchar2(10) 
constraint nn_reg_presentation not null, date_registration date, date_unregistration date, num_of_prev_attempts number, studied_credits number,
 final_result varchar2(20), constraint fk_reg_student foreign key (id_student) references students(id_student),
constraint fk_reg_course foreign key (code_module, code_presentation) references courses(code_module, code_presentation),
constraint uq_reg_student_course unique (id_student, code_module, code_presentation),
constraint chk_reg_attempts check (num_of_prev_attempts >= 0), constraint chk_reg_credits check (studied_credits > 0),
constraint chk_reg_result check (final_result in ('Pass', 'Fail', 'Withdrawn', 'Distinction')),
constraint chk_reg_dates check (date_unregistration is null or date_unregistration >= date_registration));

-- Step 7: ASSESSMENTS
create table assessments (
 id_assessment number constraint pk_assessments primary key, code_module varchar2(10) constraint nn_assess_module not null,
code_presentation varchar2(10) constraint nn_assess_presentation not null, assessment_type varchar2(10) constraint nn_assess_type not null,
due_day number, due_date date constraint nn_assess_due not null, weight number,
constraint fk_assess_course foreign key (code_module, code_presentation) references courses(code_module, code_presentation),
constraint chk_assess_type check (assessment_type in ('TMA', 'CMA', 'Exam')),
constraint chk_assess_weight check (weight between 0 and 100));

-- Step 8: SUBMISSIONS
create table submissions (
submission_id number generated always as identity constraint pk_submissions primary key, registration_id number constraint nn_sub_reg not null, id_assessment number constraint nn_sub_assess not null,
submitted_day number, submitted_date date, score number, is_banked char(1), is_late char(1),
days_late number, constraint fk_sub_registration foreign key (registration_id) references registration(registration_id),
constraint fk_sub_assessment foreign key (id_assessment) references assessments(id_assessment), constraint uq_sub_reg_assess unique (registration_id, id_assessment),
constraint chk_sub_score check (score between 0 and 100), constraint chk_sub_banked check (is_banked in ('Y', 'N')),
constraint chk_sub_late check (is_late in ('Y', 'N')), constraint chk_sub_days_late check (days_late >= 0));

-- Step 9: REMINDERS
create table reminders (reminder_id number generated always as identity constraint pk_reminders primary key,
registration_id number constraint nn_rem_reg not null, id_assessment number constraint nn_rem_assess not null,
remind_date date constraint nn_rem_date not null, status varchar2(10) default 'PENDING' constraint nn_rem_status not null,
created_at date default sysdate, constraint fk_rem_registration foreign key (registration_id) references registration(registration_id),
constraint fk_rem_assessment foreign key (id_assessment) references assessments(id_assessment), constraint chk_rem_status check (status in ('PENDING', 'SENT', 'CANCELLED')), constraint uq_rem_unique unique (registration_id, id_assessment, remind_date));

-- Step 10: SUPPORT
create table support (case_id number generated always as identity constraint pk_support primary key,
registration_id number constraint nn_sup_reg not null, assigned_to number, opened_by number, reason varchar2(500) constraint nn_sup_reason not null,
status varchar2(15) default 'OPEN' constraint nn_sup_status not null, opened_at date default sysdate, closed_at date, constraint fk_sup_registration foreign key (registration_id) references registration(registration_id), constraint fk_sup_assigned foreign key (assigned_to) references users(user_id),
constraint fk_sup_opened foreign key (opened_by) references users(user_id), constraint chk_sup_status check (status in ('OPEN', 'IN_PROGRESS', 'CLOSED')),
constraint chk_sup_dates check (closed_at is null or closed_at >= opened_at));

-- Step 11: PREDICTIONS
create table predictions (
prediction_id number generated always as identity constraint pk_predictions primary key,
registration_id number constraint nn_pred_reg not null, method varchar2(30) constraint nn_pred_method not null, predicted_value number, risk_level varchar2(10),
predicted_at date default sysdate,constraint fk_pred_registration foreign key (registration_id) references registration(registration_id), constraint chk_pred_risk check (risk_level in ('LOW', 'MEDIUM', 'HIGH')));

-- Step 12: HISTORY
create table history (history_id number generated always as identity constraint pk_history primary key,
table_name varchar2(30) constraint nn_hist_table not null, record_key varchar2(100),action varchar2(10) constraint nn_hist_action not null,
old_value varchar2(4000), new_value varchar2(4000), changed_by number,
changed_at date default sysdate, constraint fk_hist_user foreign key (changed_by) references users(user_id), 
constraint chk_hist_action check (action in ('INSERT', 'UPDATE', 'DELETE')));

-- Step 13: REJECTED_ROWS
create table rejected_rows ( reject_id number generated always as identity constraint pk_rejected primary key,
 source_table varchar2(30) constraint nn_rej_table not null, raw_data varchar2(4000),
reason varchar2(500) constraint nn_rej_reason not null, rejected_at date default sysdate);