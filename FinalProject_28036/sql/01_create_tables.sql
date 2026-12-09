-- INSY 8311 Final Project | ISIMBI KABERA Ghislaine | 28036
-- Run as SOCIAL_28036 in XEPDB1.

-- Store the roles available in the system.
CREATE TABLE app_roles (
    role_code VARCHAR2(20) PRIMARY KEY,
    role_name VARCHAR2(50) NOT NULL UNIQUE
);

-- Store each user's Oracle login, role, and account status.
CREATE TABLE app_users (
    user_id NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    oracle_username VARCHAR2(128) NOT NULL UNIQUE,
    role_code VARCHAR2(20) NOT NULL,
    active_flag CHAR(1) DEFAULT 'Y' NOT NULL,

    CONSTRAINT fk_app_users_role
        FOREIGN KEY (role_code) REFERENCES app_roles (role_code),

    CONSTRAINT ck_app_users_active
        CHECK (active_flag IN ('Y', 'N'))
);

INSERT INTO app_roles (role_code, role_name)
VALUES ('ADMIN', 'Administrator');

INSERT INTO app_roles (role_code, role_name)
VALUES ('ANALYST', 'Social Media Analyst');

INSERT INTO app_roles (role_code, role_name)
VALUES ('MANAGER', 'Marketing Manager');

COMMIT;

SELECT role_code, role_name
FROM app_roles
ORDER BY role_code;

-- One batch represents one CSV import.
CREATE TABLE import_batches (
    batch_id NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    source_file VARCHAR2(255) NOT NULL,
    source_url VARCHAR2(500),
    approved_by NUMBER,
    created_at TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
    batch_status VARCHAR2(12) DEFAULT 'PENDING' NOT NULL,

    CONSTRAINT fk_batch_approver
        FOREIGN KEY (approved_by) REFERENCES app_users (user_id),

    CONSTRAINT ck_batch_status
        CHECK (batch_status IN ('PENDING', 'APPROVED', 'PROCESSED'))
);

-- Keep the raw CSV values before checking them.
CREATE TABLE tweet_staging (
    staging_id NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    batch_id NUMBER NOT NULL,
    source_row_number NUMBER NOT NULL,
    raw_tweet_id VARCHAR2(100),
    raw_created_at VARCHAR2(100),
    raw_language VARCHAR2(50),
    raw_likes VARCHAR2(50),
    raw_retweets VARCHAR2(50),
    raw_replies VARCHAR2(50),
    raw_tweet_text CLOB,
    raw_hashtags CLOB,
    raw_record CLOB NOT NULL,

    CONSTRAINT fk_staging_batch
        FOREIGN KEY (batch_id) REFERENCES import_batches (batch_id),

    CONSTRAINT uq_staging_batch_row
        UNIQUE (batch_id, source_row_number)
);

-- Record the reason and link back to the original row.
CREATE TABLE import_rejections (
    staging_id NUMBER PRIMARY KEY,
    rejection_reason VARCHAR2(500) NOT NULL,
    rejected_at TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,

    CONSTRAINT fk_rejection_staging
        FOREIGN KEY (staging_id) REFERENCES tweet_staging (staging_id)
);

SELECT table_name
FROM user_tables
ORDER BY table_name;

-- Store each language code once.
CREATE TABLE languages (
    language_code VARCHAR2(20) PRIMARY KEY
);

-- Store tweets that pass the import checks.
CREATE TABLE tweets (
    tweet_id VARCHAR2(30) PRIMARY KEY,
    staging_id NUMBER NOT NULL UNIQUE,
    language_code VARCHAR2(20) NOT NULL,
    posted_at TIMESTAMP NOT NULL,
    tweet_text CLOB NOT NULL,
    likes_count NUMBER NOT NULL,
    retweets_count NUMBER NOT NULL,
    replies_count NUMBER NOT NULL,
    engagement_score NUMBER GENERATED ALWAYS AS
        (likes_count + retweets_count + replies_count) VIRTUAL,

    CONSTRAINT fk_tweets_staging
        FOREIGN KEY (staging_id) REFERENCES tweet_staging (staging_id),

    CONSTRAINT fk_tweets_language
        FOREIGN KEY (language_code) REFERENCES languages (language_code),

    CONSTRAINT ck_tweets_likes
        CHECK (likes_count >= 0 AND likes_count = TRUNC(likes_count)),

    CONSTRAINT ck_tweets_retweets
        CHECK (retweets_count >= 0 AND retweets_count = TRUNC(retweets_count)),

    CONSTRAINT ck_tweets_replies
        CHECK (replies_count >= 0 AND replies_count = TRUNC(replies_count))
);

-- Store each distinct hashtag.
CREATE TABLE hashtags (
    hashtag_id NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    hashtag_text VARCHAR2(200 CHAR) NOT NULL UNIQUE
);

-- Link tweets to their hashtags.
CREATE TABLE tweet_hashtags (
    tweet_id VARCHAR2(30),
    hashtag_id NUMBER,

    CONSTRAINT pk_tweet_hashtags
        PRIMARY KEY (tweet_id, hashtag_id),

    CONSTRAINT fk_th_tweet
        FOREIGN KEY (tweet_id) REFERENCES tweets (tweet_id),

    CONSTRAINT fk_th_hashtag
        FOREIGN KEY (hashtag_id) REFERENCES hashtags (hashtag_id)
);

SELECT table_name
FROM user_tables
ORDER BY table_name;

-- Save a forecast, its method, and its measured error.
CREATE TABLE engagement_forecasts (
    forecast_id NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    generated_by NUMBER NOT NULL,
    forecast_date DATE NOT NULL,
    generated_at TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
    method_name VARCHAR2(30) NOT NULL,
    predicted_engagement NUMBER NOT NULL,
    mean_absolute_error NUMBER NOT NULL,

    CONSTRAINT fk_forecast_user
        FOREIGN KEY (generated_by) REFERENCES app_users (user_id),

    CONSTRAINT ck_forecast_prediction
        CHECK (predicted_engagement >= 0),

    CONSTRAINT ck_forecast_error
        CHECK (mean_absolute_error >= 0)
);

-- Store at most one alert for each forecast.
CREATE TABLE forecast_alerts (
    alert_id NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    forecast_id NUMBER NOT NULL UNIQUE,
    alert_message VARCHAR2(500) NOT NULL,
    created_at TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,

    CONSTRAINT fk_alert_forecast
        FOREIGN KEY (forecast_id)
        REFERENCES engagement_forecasts (forecast_id)
);

-- Record who performed an important action, what changed, and when.
CREATE TABLE audit_log (
    audit_id NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    actor_username VARCHAR2(128) NOT NULL,
    action_name VARCHAR2(60) NOT NULL,
    record_reference VARCHAR2(100) NOT NULL,
    change_details VARCHAR2(1000) NOT NULL,
    action_time TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL
);

SELECT table_name
FROM user_tables
ORDER BY table_name;