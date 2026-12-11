-- 03_seed_data.sql
-- seed data for roles, users, and settings since OULAD has no lecturers or system settings.(test accounts)

-- roles
insert into roles (role_name, description) values ('STUDENT', 'Can view own assessments, submission status, reminders and request support.');
insert into roles (role_name, description) values ('LECTURER', 'Reviews assigned course submissions and provides follow-up or support where needed.');
insert into roles (role_name, description) values ('ADMIN', 'Manages active users, permissions, data entry and system settings.');

-- users, the admin first (created_by is null because nobody created it)
insert into users (username, full_name, email, role_name, status, created_by) 
values ('ADMIN1', 'System Administrator', 'admin1@deadlinerescue.ac.rw', 'ADMIN', 'ACTIVE', null);

-- users, lecturers (created_by is the admin's user_id)
insert into users (username, full_name, email, role_name, status, created_by) 
values ('LEC_AAA', 'Lecturer AAA', 'lec_aaa@deadlinerescue.ac.rw', 'LECTURER', 'ACTIVE', (select user_id from users where username = 'ADMIN1'));

insert into users (username, full_name, email, role_name, status, created_by) 
values ('LEC_BBB', 'Lecturer BBB', 'lec_bbb@deadlinerescue.ac.rw', 'LECTURER', 'ACTIVE', (select user_id from users where username = 'ADMIN1'));

insert into users (username, full_name, email, role_name, status, created_by) 
values ('LEC_CCC', 'Lecturer CCC', 'lec_ccc@deadlinerescue.ac.rw', 'LECTURER', 'ACTIVE', (select user_id from users where username = 'ADMIN1'));

insert into users (username, full_name, email, role_name, status, created_by) 
values ('LEC_DDD', 'Lecturer DDD', 'lec_ddd@deadlinerescue.ac.rw', 'LECTURER', 'ACTIVE', (select user_id from users where username = 'ADMIN1'));

insert into users (username, full_name, email, role_name, status, created_by) 
values ('LEC_EEE', 'Lecturer EEE', 'lec_eee@deadlinerescue.ac.rw', 'LECTURER', 'ACTIVE', (select user_id from users where username = 'ADMIN1'));

insert into users (username, full_name, email, role_name, status, created_by) 
values ('LEC_FFF', 'Lecturer FFF', 'lec_fff@deadlinerescue.ac.rw', 'LECTURER', 'ACTIVE', (select user_id from users where username = 'ADMIN1'));

-- making one lecturer inactive for rule 3 demo
insert into users (username, full_name, email, role_name, status, created_by) 
values ('LEC_GGG', 'Lecturer GGG', 'lec_ggg@deadlinerescue.ac.rw', 'LECTURER', 'INACTIVE', (select user_id from users where username = 'ADMIN1'));

-- settings (in order to pretend today is 2014-11-18 to have 3 deadlines in the next 7 days)
insert into settings (setting_name, setting_value, updated_by) 
values ('CURRENT_DATE', '2014-11-18', (select user_id from users where username = 'ADMIN1'));

-- commit
commit;

-- tested and checked the inserted rows with the following queries.
select user_id, username, role_name, status, created_by from users;
select * from settings;