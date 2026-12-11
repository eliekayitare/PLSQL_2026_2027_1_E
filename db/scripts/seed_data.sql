-- ==========================================================
-- seed_data.sql
-- Dummy data for the live demo (Safe to run multiple times)
-- ==========================================================

-- 1. Create Roles
INSERT INTO role (role_name, description) VALUES 
('ADMIN', 'System Administrator'),
('PARENT', 'Parent or Guardian'),
('CAREGIVER', 'Support Worker')
ON CONFLICT DO NOTHING;

-- 2. Create Users (Password is 'password123' for all, hashed)
INSERT INTO app_user (user_id, email, password_hash, is_active) VALUES 
('11111111-1111-1111-1111-111111111111', 'admin@autismcare.rw', 'hash123', TRUE),
('22222222-2222-2222-2222-222222222222', 'parent@gmail.com', 'hash123', TRUE),
('33333333-3333-3333-3333-333333333333', 'caregiver@gmail.com', 'hash123', TRUE),
('44444444-4444-4444-4444-444444444444', 'inactive@test.com', 'hash123', FALSE)
ON CONFLICT DO NOTHING;

-- 3. Assign Roles to Users
INSERT INTO user_role (user_id, role_id) 
SELECT '11111111-1111-1111-1111-111111111111', role_id FROM role WHERE role_name = 'ADMIN'
ON CONFLICT DO NOTHING;

INSERT INTO user_role (user_id, role_id) 
SELECT '22222222-2222-2222-2222-222222222222', role_id FROM role WHERE role_name = 'PARENT'
ON CONFLICT DO NOTHING;

INSERT INTO user_role (user_id, role_id) 
SELECT '33333333-3333-3333-3333-333333333333', role_id FROM role WHERE role_name = 'CAREGIVER'
ON CONFLICT DO NOTHING;

-- 4. Create a Child
INSERT INTO child (child_id, first_name, last_name, date_of_birth, unique_identifier) VALUES 
('55555555-5555-5555-5555-555555555555', 'Eloge', 'Mugisha', '2018-05-15', 'CH-001')
ON CONFLICT DO NOTHING;

-- 5. Link Parent to Child
INSERT INTO guardian_child (guardian_id, child_id, relationship) VALUES 
('22222222-2222-2222-2222-222222222222', '55555555-5555-5555-5555-555555555555', 'Mother')
ON CONFLICT DO NOTHING;

-- 6. Assign Caregiver to Child
INSERT INTO caregiver_assignment (caregiver_id, child_id, status) VALUES 
('33333333-3333-3333-3333-333333333333', '55555555-5555-5555-5555-555555555555', 'ACTIVE')
ON CONFLICT DO NOTHING;

-- 7. Create a Support Goal
INSERT INTO support_goal (goal_id, child_id, description, status) VALUES 
('66666666-6666-6666-6666-666666666666', '55555555-5555-5555-5555-555555555555', 'Improve eye contact during playtime', 'IN_PROGRESS')
ON CONFLICT DO NOTHING;

-- 8. Create Activity Catalogue
INSERT INTO activity_catalogue (activity_id, activity_name, support_area) VALUES 
('77777777-7777-7777-7777-777777777777', 'Color Matching Game', 'Cognitive'),
('88888888-8888-8888-8888-888888888888', 'Sensory Play', 'Motor Skills')
ON CONFLICT DO NOTHING;

-- 9. Record a Completed Activity
-- We wrap this in a check so we don't insert the same activity multiple times.
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM activity_record WHERE child_id = '55555555-5555-5555-5555-555555555555') THEN
        CALL sp_record_activity(
            '33333333-3333-3333-3333-333333333333', -- Caregiver
            '55555555-5555-5555-5555-555555555555', -- Child
            '77777777-7777-7777-7777-777777777777', -- Activity
            '66666666-6666-6666-6666-666666666666', -- Goal
            CURRENT_DATE, 
            'COMPLETED', 
            'Eloge matched all the colors correctly.'
        );
    END IF;
END $$;

-- 10. Record an Observation
INSERT INTO observation (child_id, goal_id, recorded_by, observation_date, content) 
SELECT '55555555-5555-5555-5555-555555555555', '66666666-6666-6666-6666-666666666666', '22222222-2222-2222-2222-222222222222', CURRENT_DATE, 'Noticed Eloge making much better eye contact today.'
WHERE NOT EXISTS (SELECT 1 FROM observation WHERE child_id = '55555555-5555-5555-5555-555555555555');