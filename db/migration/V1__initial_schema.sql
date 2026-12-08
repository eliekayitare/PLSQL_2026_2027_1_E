-- ==========================================================
-- V1__initial_schema.sql
-- Autism Care and Development Support Monitoring System
-- Database: PostgreSQL
-- ==========================================================

-- 1. IDENTITY & ACCESS CONTROL
-- ----------------------------------------------------------
CREATE TABLE role (
    role_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    role_name VARCHAR(50) NOT NULL UNIQUE,
    description TEXT,
    CONSTRAINT ck_role_name CHECK (role_name IN ('PARENT', 'CAREGIVER', 'ADMIN'))
);

CREATE TABLE app_user (
    user_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    email VARCHAR(255) NOT NULL UNIQUE,
    password_hash VARCHAR(255) NOT NULL,
    is_active BOOLEAN DEFAULT TRUE NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT ck_user_email CHECK (email LIKE '%@%.%')
);

CREATE TABLE user_role (
    user_id UUID NOT NULL,
    role_id UUID NOT NULL,
    PRIMARY KEY (user_id, role_id),
    CONSTRAINT fk_ur_user FOREIGN KEY (user_id) REFERENCES app_user(user_id) ON DELETE CASCADE,
    CONSTRAINT fk_ur_role FOREIGN KEY (role_id) REFERENCES role(role_id) ON DELETE CASCADE
);

-- 2. CHILD & FAMILY
-- ----------------------------------------------------------
CREATE TABLE child (
    child_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    first_name VARCHAR(100) NOT NULL,
    last_name VARCHAR(100) NOT NULL,
    date_of_birth DATE NOT NULL,
    unique_identifier VARCHAR(50) NOT NULL UNIQUE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT ck_child_dob CHECK (date_of_birth <= CURRENT_DATE)
);

CREATE TABLE guardian_child (
    guardian_id UUID NOT NULL,
    child_id UUID NOT NULL,
    relationship VARCHAR(50) NOT NULL,
    PRIMARY KEY (guardian_id, child_id),
    CONSTRAINT fk_gc_guardian FOREIGN KEY (guardian_id) REFERENCES app_user(user_id) ON DELETE CASCADE,
    CONSTRAINT fk_gc_child FOREIGN KEY (child_id) REFERENCES child(child_id) ON DELETE CASCADE
);

-- 3. CARE ASSIGNMENT
-- ----------------------------------------------------------
CREATE TABLE caregiver_assignment (
    assignment_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    caregiver_id UUID NOT NULL,
    child_id UUID NOT NULL,
    status VARCHAR(20) DEFAULT 'ACTIVE' NOT NULL,
    assigned_date DATE DEFAULT CURRENT_DATE NOT NULL,
    CONSTRAINT fk_ca_caregiver FOREIGN KEY (caregiver_id) REFERENCES app_user(user_id) ON DELETE CASCADE,
    CONSTRAINT fk_ca_child FOREIGN KEY (child_id) REFERENCES child(child_id) ON DELETE CASCADE,
    CONSTRAINT ck_ca_status CHECK (status IN ('ACTIVE', 'INACTIVE')),
    CONSTRAINT uq_caregiver_child UNIQUE (caregiver_id, child_id)
);

-- 4. GOALS
-- ----------------------------------------------------------
CREATE TABLE support_goal (
    goal_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    child_id UUID NOT NULL,
    description TEXT NOT NULL,
    status VARCHAR(20) DEFAULT 'PLANNED' NOT NULL,
    target_date DATE,
    CONSTRAINT fk_sg_child FOREIGN KEY (child_id) REFERENCES child(child_id) ON DELETE CASCADE,
    CONSTRAINT ck_sg_status CHECK (status IN ('PLANNED', 'IN_PROGRESS', 'ACHIEVED', 'CANCELLED'))
);

-- 5. ACTIVITY CATALOGUE & RECORDS
-- ----------------------------------------------------------
CREATE TABLE activity_catalogue (
    activity_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    activity_name VARCHAR(150) NOT NULL UNIQUE,
    description TEXT,
    support_area VARCHAR(100),
    is_active BOOLEAN DEFAULT TRUE
);

CREATE TABLE activity_record (
    record_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    child_id UUID NOT NULL,
    activity_id UUID NOT NULL,
    goal_id UUID, -- Optional link to a goal
    recorded_by UUID NOT NULL,
    activity_date DATE NOT NULL,
    status VARCHAR(20) DEFAULT 'COMPLETED' NOT NULL,
    notes TEXT,
    CONSTRAINT fk_ar_child FOREIGN KEY (child_id) REFERENCES child(child_id) ON DELETE CASCADE,
    CONSTRAINT fk_ar_activity FOREIGN KEY (activity_id) REFERENCES activity_catalogue(activity_id),
    CONSTRAINT fk_ar_goal FOREIGN KEY (goal_id) REFERENCES support_goal(goal_id) ON DELETE SET NULL,
    CONSTRAINT fk_ar_user FOREIGN KEY (recorded_by) REFERENCES app_user(user_id),
    CONSTRAINT ck_ar_status CHECK (status IN ('COMPLETED', 'PARTIAL', 'MISSED')),
    CONSTRAINT ck_ar_date CHECK (activity_date <= CURRENT_DATE)
);

-- 6. OBSERVATIONS
-- ----------------------------------------------------------
CREATE TABLE observation (
    observation_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    child_id UUID NOT NULL,
    goal_id UUID,
    recorded_by UUID NOT NULL,
    observation_date DATE NOT NULL,
    content TEXT NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_obs_child FOREIGN KEY (child_id) REFERENCES child(child_id) ON DELETE CASCADE,
    CONSTRAINT fk_obs_goal FOREIGN KEY (goal_id) REFERENCES support_goal(goal_id) ON DELETE SET NULL,
    CONSTRAINT fk_obs_user FOREIGN KEY (recorded_by) REFERENCES app_user(user_id),
    CONSTRAINT ck_obs_date CHECK (observation_date <= CURRENT_DATE),
    CONSTRAINT ck_obs_content CHECK (LENGTH(content) > 5)
);

-- 7. AUDIT HISTORY
-- ----------------------------------------------------------
-- Note: changed_by is the APPLICATION user, not the DB user.
CREATE TABLE audit_event (
    audit_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    table_name VARCHAR(100) NOT NULL,
    action_type VARCHAR(20) NOT NULL,
    record_id UUID NOT NULL,
    changed_by UUID, -- App user who triggered the change
    change_timestamp TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    old_data JSONB,
    new_data JSONB,
    CONSTRAINT fk_audit_user FOREIGN KEY (changed_by) REFERENCES app_user(user_id) ON DELETE SET NULL,
    CONSTRAINT ck_audit_action CHECK (action_type IN ('INSERT', 'UPDATE', 'DELETE'))
);