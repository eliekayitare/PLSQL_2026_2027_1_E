--staging tables 

-- 1. courses 
create table stag_courses ( code_module varchar2(50), code_presentation varchar2(50), module_presentation_length varchar2(50));

-- 2. assessments 
create table stag_assessments (code_module varchar2(50), code_presentation varchar2(50), id_assessment varchar2(50),
assessment_type varchar2(50), assessment_date varchar2(50), weight varchar2(50));

-- 3. student registration 
create table stag_studentregistration ( code_module varchar2(50), code_presentation varchar2(50), 
id_student varchar2(50), date_registration varchar2(50), date_unregistration varchar2(50));

-- 4. student info 
create table stag_studentinfo ( code_module varchar2(50), code_presentation varchar2(50),
 id_student varchar2(50), gender varchar2(50), region varchar2(50), highest_education varchar2(50),
imd_band varchar2(50), age_band varchar2(50), num_of_prev_attempts varchar2(50), studied_credits varchar2(50),
disability varchar2(50), final_result varchar2(50));

-- 5. student assessment 
create table stag_studentassessment ( id_assessment varchar2(50), id_student varchar2(50), 
date_submitted varchar2(50), is_banked varchar2(50), score varchar2(50));



