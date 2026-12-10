-- ============================================================================
-- Student Name : IZERE UMWALI CHRISTA
-- Student ID   : 28285
-- File         : 01_gympulse_schema.sql
-- Project      : GymPulse Rwanda (INSY 8311 Final Project)
-- Purpose      : 12 normalized tables, constraints, and sequences
-- ============================================================================

SET DEFINE OFF;

-- Clean re-run order (drop child tables first, then parent tables)
DROP TABLE gp_class_bookings PURGE;
DROP TABLE gp_workout_recommendations PURGE;
DROP TABLE gp_workout_sessions PURGE;
DROP TABLE gp_subscriptions PURGE;
DROP TABLE gp_members PURGE;
DROP TABLE gp_trainers PURGE;
DROP TABLE gp_group_classes PURGE;
DROP TABLE gp_equipment PURGE;
DROP TABLE gp_membership_tiers PURGE;
DROP TABLE gp_users PURGE;
DROP TABLE gp_rejected_staging_rows PURGE;
DROP TABLE gp_audit_log PURGE;

DROP SEQUENCE gp_user_seq;
DROP SEQUENCE gp_tier_seq;
DROP SEQUENCE gp_trainer_seq;
DROP SEQUENCE gp_member_seq;
DROP SEQUENCE gp_sub_seq;
DROP SEQUENCE gp_session_seq;
DROP SEQUENCE gp_rec_seq;
DROP SEQUENCE gp_class_seq;
DROP SEQUENCE gp_booking_seq;
DROP SEQUENCE gp_equip_seq;
DROP SEQUENCE gp_reject_seq;
DROP SEQUENCE gp_audit_seq;

-- Sequences
CREATE SEQUENCE gp_user_seq    START WITH 100 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE gp_tier_seq    START WITH 10  INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE gp_trainer_seq START WITH 200 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE gp_member_seq  START WITH 1000 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE gp_sub_seq     START WITH 5000 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE gp_session_seq START WITH 10000 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE gp_rec_seq     START WITH 1 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE gp_class_seq   START WITH 50 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE gp_booking_seq START WITH 1 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE gp_equip_seq   START WITH 300 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE gp_reject_seq  START WITH 1 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE gp_audit_seq   START WITH 1 INCREMENT BY 1 NOCACHE;

-- 1. GP_USERS (Roles & Account Status)
CREATE TABLE gp_users (
    user_id        NUMBER        CONSTRAINT pk_gp_users PRIMARY KEY,
    username       VARCHAR2(80)  CONSTRAINT uq_gp_users_username UNIQUE NOT NULL,
    full_name      VARCHAR2(120) NOT NULL,
    role_name      VARCHAR2(30)  NOT NULL,
    account_status VARCHAR2(20)  DEFAULT 'ACTIVE' NOT NULL,
    created_at     TIMESTAMP     DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT chk_gp_users_role   CHECK (role_name IN ('GYM_MEMBER', 'FITNESS_TRAINER', 'GYM_ADMIN')),
    CONSTRAINT chk_gp_users_status CHECK (account_status IN ('ACTIVE', 'INACTIVE', 'SUSPENDED'))
);

-- 2. GP_MEMBERSHIP_TIERS (Approved Tiers)
CREATE TABLE gp_membership_tiers (
    tier_id          NUMBER        CONSTRAINT pk_gp_tiers PRIMARY KEY,
    tier_name        VARCHAR2(30)  CONSTRAINT uq_gp_tiers_name UNIQUE NOT NULL,
    monthly_fee_rwf  NUMBER(10,2)  NOT NULL,
    includes_sauna   VARCHAR2(5)   DEFAULT 'NO' NOT NULL,
    includes_drinks  VARCHAR2(5)   DEFAULT 'NO' NOT NULL,
    max_weekly_visits NUMBER(2)    DEFAULT 7 NOT NULL,
    CONSTRAINT chk_gp_tier_name   CHECK (tier_name IN ('Standard', 'Premium', 'VIP')),
    CONSTRAINT chk_gp_tier_fee    CHECK (monthly_fee_rwf > 0),
    CONSTRAINT chk_gp_tier_sauna  CHECK (includes_sauna IN ('YES', 'NO')),
    CONSTRAINT chk_gp_tier_drinks CHECK (includes_drinks IN ('YES', 'NO')),
    CONSTRAINT chk_gp_tier_visits CHECK (max_weekly_visits BETWEEN 1 AND 21)
);

-- 3. GP_TRAINERS
CREATE TABLE gp_trainers (
    trainer_id     NUMBER        CONSTRAINT pk_gp_trainers PRIMARY KEY,
    user_id        NUMBER        CONSTRAINT fk_gp_trainer_user REFERENCES gp_users(user_id),
    trainer_name   VARCHAR2(120) CONSTRAINT uq_gp_trainer_name UNIQUE NOT NULL,
    specialty      VARCHAR2(80)  NOT NULL,
    trainer_status VARCHAR2(20)  DEFAULT 'ACTIVE' NOT NULL,
    hire_date      DATE          DEFAULT SYSDATE NOT NULL,
    CONSTRAINT chk_gp_trainer_status CHECK (trainer_status IN ('ACTIVE', 'INACTIVE'))
);

-- 4. GP_MEMBERS (Core Member Records)
CREATE TABLE gp_members (
    member_id             NUMBER        CONSTRAINT pk_gp_members PRIMARY KEY,
    source_staging_id     NUMBER,
    user_id               NUMBER        CONSTRAINT fk_gp_member_user REFERENCES gp_users(user_id),
    tier_id               NUMBER        CONSTRAINT fk_gp_member_tier REFERENCES gp_membership_tiers(tier_id) NOT NULL,
    trainer_id            NUMBER        CONSTRAINT fk_gp_member_trainer REFERENCES gp_trainers(trainer_id),
    full_name             VARCHAR2(120) NOT NULL,
    gender                VARCHAR2(15)  NOT NULL,
    birthday              DATE          NOT NULL,
    age                   NUMBER(3)     NOT NULL,
    membership_start_date DATE          NOT NULL,
    membership_end_date   DATE          NOT NULL,
    member_status         VARCHAR2(20)  DEFAULT 'ACTIVE' NOT NULL,
    visit_per_week        NUMBER(2)     DEFAULT 1 NOT NULL,
    days_per_week         VARCHAR2(100),
    avg_time_check_in     VARCHAR2(20),
    avg_time_check_out    VARCHAR2(20),
    avg_time_in_gym       NUMBER(5)     DEFAULT 60 NOT NULL,
    drink_abo             VARCHAR2(5)   DEFAULT 'NO' NOT NULL,
    fav_drink             VARCHAR2(120),
    uses_sauna            VARCHAR2(5)   DEFAULT 'NO' NOT NULL,
    created_at            TIMESTAMP     DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT chk_gp_member_gender CHECK (gender IN ('Male', 'Female', 'Other')),
    CONSTRAINT chk_gp_member_age    CHECK (age >= 16 AND age <= 110),
    CONSTRAINT chk_gp_member_dates  CHECK (membership_start_date >= birthday AND membership_end_date >= membership_start_date),
    CONSTRAINT chk_gp_member_status CHECK (member_status IN ('ACTIVE', 'EXPIRED', 'INACTIVE', 'SUSPENDED')),
    CONSTRAINT chk_gp_member_visits CHECK (visit_per_week BETWEEN 0 AND 21),
    CONSTRAINT chk_gp_member_gymmin CHECK (avg_time_in_gym BETWEEN 5 AND 600),
    CONSTRAINT chk_gp_member_drink  CHECK (drink_abo IN ('YES', 'NO')),
    CONSTRAINT chk_gp_member_sauna  CHECK (uses_sauna IN ('YES', 'NO'))
);

-- 5. GP_SUBSCRIPTIONS (Subscription & Renewal History)
CREATE TABLE gp_subscriptions (
    subscription_id NUMBER        CONSTRAINT pk_gp_subscriptions PRIMARY KEY,
    member_id       NUMBER        CONSTRAINT fk_gp_sub_member REFERENCES gp_members(member_id) ON DELETE CASCADE NOT NULL,
    tier_id         NUMBER        CONSTRAINT fk_gp_sub_tier REFERENCES gp_membership_tiers(tier_id) NOT NULL,
    start_date      DATE          NOT NULL,
    end_date        DATE          NOT NULL,
    amount_paid_rwf NUMBER(10,2)  NOT NULL,
    sub_status      VARCHAR2(20)  DEFAULT 'ACTIVE' NOT NULL,
    created_at      TIMESTAMP     DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT chk_gp_sub_dates  CHECK (end_date >= start_date),
    CONSTRAINT chk_gp_sub_amount CHECK (amount_paid_rwf >= 0),
    CONSTRAINT chk_gp_sub_status CHECK (sub_status IN ('ACTIVE', 'EXPIRED', 'CANCELLED'))
);

-- 6. GP_WORKOUT_SESSIONS
CREATE TABLE gp_workout_sessions (
    session_id      NUMBER        CONSTRAINT pk_gp_sessions PRIMARY KEY,
    member_id       NUMBER        CONSTRAINT fk_gp_sess_member REFERENCES gp_members(member_id) ON DELETE CASCADE NOT NULL,
    trainer_id      NUMBER        CONSTRAINT fk_gp_sess_trainer REFERENCES gp_trainers(trainer_id),
    session_date    DATE          NOT NULL,
    workout_type    VARCHAR2(40)  NOT NULL,
    duration_mins   NUMBER(4)     NOT NULL,
    calories_burned NUMBER(6,1)   NOT NULL,
    notes           VARCHAR2(250),
    created_at      TIMESTAMP     DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT chk_gp_sess_type     CHECK (workout_type IN ('Aerobic', 'Cardio', 'Strength', 'HIIT', 'Yoga', 'Recovery')),
    CONSTRAINT chk_gp_sess_duration CHECK (duration_mins BETWEEN 5 AND 360),
    CONSTRAINT chk_gp_sess_calories CHECK (calories_burned >= 0)
);

-- 7. GP_WORKOUT_RECOMMENDATIONS (Automated Next-Week Suggestions)
CREATE TABLE gp_workout_recommendations (
    recommendation_id NUMBER        CONSTRAINT pk_gp_recs PRIMARY KEY,
    member_id         NUMBER        CONSTRAINT fk_gp_rec_member REFERENCES gp_members(member_id) ON DELETE CASCADE NOT NULL,
    week_reference    DATE          NOT NULL,
    dominant_focus    VARCHAR2(40)  NOT NULL,
    suggested_focus   VARCHAR2(40)  NOT NULL,
    suggestion_reason VARCHAR2(300) NOT NULL,
    generated_at      TIMESTAMP     DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT uq_gp_rec_member_week UNIQUE (member_id, week_reference)
);

-- 8. GP_GROUP_CLASSES
CREATE TABLE gp_group_classes (
    class_id      NUMBER        CONSTRAINT pk_gp_classes PRIMARY KEY,
    class_name    VARCHAR2(100) CONSTRAINT uq_gp_class_name UNIQUE NOT NULL,
    trainer_id    NUMBER        CONSTRAINT fk_gp_class_trainer REFERENCES gp_trainers(trainer_id),
    max_capacity  NUMBER(3)     NOT NULL,
    booked_count  NUMBER(3)     DEFAULT 0 NOT NULL,
    schedule_day  VARCHAR2(20)  NOT NULL,
    CONSTRAINT chk_gp_class_cap     CHECK (max_capacity BETWEEN 1 AND 200),
    CONSTRAINT chk_gp_class_booked  CHECK (booked_count >= 0 AND booked_count <= max_capacity)
);

-- 9. GP_CLASS_BOOKINGS
CREATE TABLE gp_class_bookings (
    booking_id     NUMBER        CONSTRAINT pk_gp_bookings PRIMARY KEY,
    class_id       NUMBER        CONSTRAINT fk_gp_book_class REFERENCES gp_group_classes(class_id) ON DELETE CASCADE NOT NULL,
    member_id      NUMBER        CONSTRAINT fk_gp_book_member REFERENCES gp_members(member_id) ON DELETE CASCADE NOT NULL,
    booking_date   DATE          DEFAULT SYSDATE NOT NULL,
    booking_status VARCHAR2(20)  DEFAULT 'BOOKED' NOT NULL,
    CONSTRAINT chk_gp_book_status CHECK (booking_status IN ('BOOKED', 'CANCELLED', 'ATTENDED')),
    CONSTRAINT uq_gp_book_unique  UNIQUE (class_id, member_id, booking_date)
);

-- 10. GP_EQUIPMENT
CREATE TABLE gp_equipment (
    equipment_id       NUMBER        CONSTRAINT pk_gp_equip PRIMARY KEY,
    equipment_name     VARCHAR2(100) CONSTRAINT uq_gp_equip_name UNIQUE NOT NULL,
    category           VARCHAR2(40)  NOT NULL,
    usage_hours        NUMBER(7,1)   DEFAULT 0 NOT NULL,
    maintenance_thresh NUMBER(7,1)   DEFAULT 250 NOT NULL,
    equip_status       VARCHAR2(20)  DEFAULT 'OPERATIONAL' NOT NULL,
    CONSTRAINT chk_gp_equip_hours  CHECK (usage_hours >= 0),
    CONSTRAINT chk_gp_equip_thresh CHECK (maintenance_thresh > 0),
    CONSTRAINT chk_gp_equip_status CHECK (equip_status IN ('OPERATIONAL', 'MAINTENANCE_NEEDED', 'OUT_OF_SERVICE'))
);

-- 11. GP_REJECTED_STAGING_ROWS (Bad Rows + Rejection Reasons)
CREATE TABLE gp_rejected_staging_rows (
    reject_id      NUMBER         CONSTRAINT pk_gp_rejected PRIMARY KEY,
    batch_id       VARCHAR2(40)   NOT NULL,
    staging_id     NUMBER,
    raw_gender     VARCHAR2(50),
    raw_birthday   VARCHAR2(50),
    raw_age        NUMBER,
    raw_tier       VARCHAR2(80),
    reject_reason  VARCHAR2(400)  NOT NULL,
    rejected_at    TIMESTAMP      DEFAULT SYSTIMESTAMP NOT NULL
);

-- 12. GP_AUDIT_LOG (History: Who, What Changed, When)
CREATE TABLE gp_audit_log (
    audit_id       NUMBER         CONSTRAINT pk_gp_audit PRIMARY KEY,
    actor_user     VARCHAR2(100)  DEFAULT USER NOT NULL,
    actor_role     VARCHAR2(30),
    table_name     VARCHAR2(50)   NOT NULL,
    record_id      VARCHAR2(60),
    action_type    VARCHAR2(40)   NOT NULL,
    old_value      VARCHAR2(400),
    new_value      VARCHAR2(400),
    event_time     TIMESTAMP      DEFAULT SYSTIMESTAMP NOT NULL
);

COMMIT;


