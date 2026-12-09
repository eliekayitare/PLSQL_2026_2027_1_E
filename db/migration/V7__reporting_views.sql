-- ==========================================================
-- V7__reporting_views.sql
-- Analytical Views for Reports & Dashboards
-- ==========================================================

-- 1. View: Detailed Activity History for a Child
-- Answers: "Which support activities have been recorded for a particular child?"
CREATE OR REPLACE VIEW vw_child_activity_history AS
SELECT 
    c.child_id,
    c.first_name || ' ' || c.last_name AS child_name,
    ac.activity_name,
    sg.description AS goal_description,
    ar.activity_date,
    ar.status AS completion_status,
    u.email AS recorded_by_user,
    ar.notes
FROM activity_record ar
JOIN child c ON ar.child_id = c.child_id
JOIN activity_catalogue ac ON ar.activity_id = ac.activity_id
LEFT JOIN support_goal sg ON ar.goal_id = sg.goal_id
JOIN app_user u ON ar.recorded_by = u.user_id;


-- 2. View: Activity Completion Summary
-- Answers: "How many planned activities were completed during a selected period?"
CREATE OR REPLACE VIEW vw_activity_completion_summary AS
SELECT 
    DATE_TRUNC('month', activity_date) AS activity_month,
    status AS completion_status,
    COUNT(record_id) AS total_records
FROM activity_record
GROUP BY DATE_TRUNC('month', activity_date), status
ORDER BY activity_month DESC;


-- 3. View: Caregiver Participation Summary
-- Answers: "Which caregivers have recorded activities and observations for each child?"
CREATE OR REPLACE VIEW vw_caregiver_participation AS
SELECT 
    u.user_id AS caregiver_id,
    u.email AS caregiver_email,
    COUNT(DISTINCT ar.record_id) AS total_activities_recorded,
    COUNT(DISTINCT o.observation_id) AS total_observations_recorded
FROM app_user u
LEFT JOIN activity_record ar ON u.user_id = ar.recorded_by
LEFT JOIN observation o ON u.user_id = o.recorded_by
WHERE u.user_id IN (SELECT user_id FROM user_role ur JOIN role r ON ur.role_id = r.role_id WHERE r.role_name = 'CAREGIVER')
GROUP BY u.user_id, u.email;


-- 4. View: NSCH Dataset Analysis (Population Level)
-- Answers: "What patterns can be observed in the public dataset?"
-- (This will be useful once the dataset is fully loaded).
CREATE OR REPLACE VIEW vw_nsch_autism_summary AS
SELECT 
    sc_age_years AS age_group,
    sc_sex AS gender,
    k2q35a AS ever_told_autism,
    COUNT(*) AS total_respondents
FROM stg_nsch_2024
WHERE validation_status = 'VALID'
GROUP BY sc_age_years, sc_sex, k2q35a
ORDER BY sc_age_years, sc_sex;