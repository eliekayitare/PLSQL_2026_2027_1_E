-- Name: ISIMBI KABERA Ghislaine | Student ID: 28036
-- Course: INSY 8311 Database Development with PL/SQL
-- Run as SOCIAL_28036 in XEPDB1.
-- Purpose: Provide role-checked reports, forecasts, and alerts for SQL Developer.

CREATE OR REPLACE PACKAGE report_pkg AUTHID DEFINER AS
    FUNCTION current_role RETURN VARCHAR2;
    PROCEDURE show_forecast_comparison;
    PROCEDURE chart_data(p_daily OUT SYS_REFCURSOR, p_tags OUT SYS_REFCURSOR);
    PROCEDURE show_top_tweets;
    PROCEDURE show_top_hashtags;
    PROCEDURE show_engagement_by_time;
    PROCEDURE show_engagement_by_language;
    PROCEDURE show_daily_engagement;
    PROCEDURE generate_forecast;
    PROCEDURE show_forecasts;
END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg AS

    -- Check the signed-in user's account before running a report.
    FUNCTION current_role RETURN VARCHAR2 IS
        v_role   app_users.role_code%TYPE;
        v_active app_users.active_flag%TYPE;
    BEGIN
        SELECT role_code, active_flag
        INTO v_role, v_active
        FROM app_users
        WHERE oracle_username = SYS_CONTEXT('USERENV', 'SESSION_USER');

        IF v_active = 'N' THEN
            RAISE_APPLICATION_ERROR(-20010, 'Your account is inactive.');
        END IF;

        IF v_role NOT IN ('ADMIN', 'ANALYST', 'MANAGER') THEN
            RAISE_APPLICATION_ERROR(-20011, 'Your role cannot view reports.');
        END IF;
        RETURN v_role;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20013, 'Your Oracle login is not registered.');
    END current_role;

    PROCEDURE check_report_access IS
        v_role app_users.role_code%TYPE;
    BEGIN
        v_role := current_role;
    END check_report_access;

    PROCEDURE chart_data(p_daily OUT SYS_REFCURSOR, p_tags OUT SYS_REFCURSOR) IS
    BEGIN
        check_report_access;
        OPEN p_daily FOR
            SELECT TO_CHAR(TRUNC(posted_at), 'YYYY-MM-DD'),
                   COUNT(*), ROUND(AVG(engagement_score), 2)
            FROM tweets
            GROUP BY TRUNC(posted_at)
            ORDER BY TRUNC(posted_at);
        OPEN p_tags FOR
            SELECT h.hashtag_text, SUM(t.likes_count), SUM(t.retweets_count)
            FROM hashtags h
            JOIN tweet_hashtags th ON th.hashtag_id = h.hashtag_id
            JOIN tweets t ON t.tweet_id = th.tweet_id
            GROUP BY h.hashtag_text
            ORDER BY SUM(t.likes_count + t.retweets_count) DESC, h.hashtag_text
            FETCH FIRST 5 ROWS ONLY;
    END chart_data;
  -- List the five tweets with the highest engagement.
    PROCEDURE show_top_tweets IS
        v_rank NUMBER := 0;
    BEGIN
        check_report_access;

        DBMS_OUTPUT.PUT_LINE('Top 5 tweets by total engagement');

        FOR tweet_row IN (
            SELECT tweet_id, likes_count, retweets_count,
                   replies_count, engagement_score
            FROM tweets
            ORDER BY engagement_score DESC, tweet_id
            FETCH FIRST 5 ROWS ONLY
        ) LOOP
            v_rank := v_rank + 1;

            DBMS_OUTPUT.PUT_LINE(
                v_rank || '. Tweet ' || tweet_row.tweet_id
                || ' | Total: ' || tweet_row.engagement_score
                || ' | Likes: ' || tweet_row.likes_count
                || ' | Retweets: ' || tweet_row.retweets_count
                || ' | Replies: ' || tweet_row.replies_count
            );
        END LOOP;

        IF v_rank = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No clean tweets are available.');
        END IF;
    END show_top_tweets;
 -- Compare hashtags by combined likes and retweets.
        PROCEDURE show_top_hashtags IS
    BEGIN
        check_report_access;

        DBMS_OUTPUT.PUT_LINE('Top 5 hashtags by likes and retweets');

        FOR tag_row IN (
            SELECT h.hashtag_text,
                   COUNT(*) AS tweet_count,
                   SUM(t.likes_count) AS total_likes,
                   SUM(t.retweets_count) AS total_retweets
            FROM hashtags h
            JOIN tweet_hashtags th ON th.hashtag_id = h.hashtag_id
            JOIN tweets t ON t.tweet_id = th.tweet_id
            GROUP BY h.hashtag_text
            ORDER BY SUM(t.likes_count + t.retweets_count) DESC,
                     h.hashtag_text
            FETCH FIRST 5 ROWS ONLY
        ) LOOP
            DBMS_OUTPUT.PUT_LINE(
                '#' || tag_row.hashtag_text
                || ' | Tweets: ' || tag_row.tweet_count
                || ' | Likes: ' || tag_row.total_likes
                || ' | Retweets: ' || tag_row.total_retweets
            );
        END LOOP;
    END show_top_hashtags;
 -- Group tweets by the date and hour they were posted.
        PROCEDURE show_engagement_by_time IS
    BEGIN
        check_report_access;

        DBMS_OUTPUT.PUT_LINE('Top 10 date and hour groups by average engagement');

        FOR time_row IN (
            SELECT TO_CHAR(posted_at, 'YYYY-MM-DD HH24') AS posting_hour,
                   COUNT(*) AS tweet_count,
                   AVG(engagement_score) AS avg_engagement
            FROM tweets
            GROUP BY TO_CHAR(posted_at, 'YYYY-MM-DD HH24')
            ORDER BY avg_engagement DESC, posting_hour
            FETCH FIRST 10 ROWS ONLY
        ) LOOP
            DBMS_OUTPUT.PUT_LINE(
                time_row.posting_hour || ':00'
                || ' | Tweets: ' || time_row.tweet_count
                || ' | Average: ' || ROUND(time_row.avg_engagement, 2)
            );
        END LOOP;
    END show_engagement_by_time;

        -- Compare average engagement by language.
        PROCEDURE show_engagement_by_language IS
    BEGIN
        check_report_access;

        DBMS_OUTPUT.PUT_LINE('Top 5 languages by average engagement');

        FOR language_row IN (
            SELECT language_code,
                   COUNT(*) AS tweet_count,
                   AVG(engagement_score) AS avg_engagement
            FROM tweets
            WHERE language_code <> 'und'
            GROUP BY language_code
            ORDER BY avg_engagement DESC, language_code
            FETCH FIRST 5 ROWS ONLY
        ) LOOP
            DBMS_OUTPUT.PUT_LINE(
                language_row.language_code
                || ' | Tweets: ' || language_row.tweet_count
                || ' | Average: ' || ROUND(language_row.avg_engagement, 2)
            );
        END LOOP;
    END show_engagement_by_language;

    -- Display daily engagement in date order.

        PROCEDURE show_daily_engagement IS
    BEGIN
        check_report_access;

        DBMS_OUTPUT.PUT_LINE('Daily engagement trend');

        FOR day_row IN (
            SELECT TRUNC(posted_at) AS posting_day,
                   COUNT(*) AS tweet_count,
                   ROUND(AVG(engagement_score), 2) AS avg_engagement
            FROM tweets
            GROUP BY TRUNC(posted_at)
            ORDER BY posting_day
        ) LOOP
            DBMS_OUTPUT.PUT_LINE(
                TO_CHAR(day_row.posting_day, 'YYYY-MM-DD')
                || ' | Tweets: ' || day_row.tweet_count
                || ' | Average interactions: ' || day_row.avg_engagement
            );
        END LOOP;
    END show_daily_engagement;

    PROCEDURE compare_methods(
        p_days OUT NUMBER, p_previous OUT NUMBER, p_moving OUT NUMBER
    ) IS
    BEGIN
        -- Compare both methods using the same historical dates.
        WITH daily AS (
            SELECT TRUNC(posted_at) AS posting_day,
                   AVG(engagement_score) AS actual_avg
            FROM tweets
            GROUP BY TRUNC(posted_at)
        ),
        predictions AS (
            SELECT posting_day,
                   actual_avg,
                   LAG(actual_avg) OVER (ORDER BY posting_day) AS previous_day,
                   AVG(actual_avg) OVER (
                       ORDER BY posting_day
                       ROWS BETWEEN 3 PRECEDING AND 1 PRECEDING
                   ) AS moving_average,
                   LAG(posting_day, 3) OVER (ORDER BY posting_day) AS third_prior_day
            FROM daily
        )
        SELECT COUNT(*),
               AVG(ABS(actual_avg - previous_day)),
               AVG(ABS(actual_avg - moving_average))
        INTO p_days, p_previous, p_moving
        FROM predictions
        WHERE third_prior_day = posting_day - 3;

        IF p_days = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20030, 'At least four consecutive days are needed to compare methods.'
            );
        END IF;

    END compare_methods;

    PROCEDURE show_forecast_comparison IS
        v_days NUMBER;
        v_previous NUMBER;
        v_moving NUMBER;
    BEGIN
        check_report_access;
        compare_methods(v_days, v_previous, v_moving);
        DBMS_OUTPUT.PUT_LINE('Same test days: ' || v_days);
        DBMS_OUTPUT.PUT_LINE('Previous-day MAE: ' || ROUND(v_previous, 4));
        DBMS_OUTPUT.PUT_LINE('Three-day average MAE: ' || ROUND(v_moving, 4));
        IF v_previous <= v_moving THEN
            DBMS_OUTPUT.PUT_LINE('Selected: PREVIOUS_DAY');
        ELSE
            DBMS_OUTPUT.PUT_LINE('Selected: THREE_DAY_AVERAGE');
        END IF;
    END show_forecast_comparison;

    -- Compare two methods, then save and audit the next-day prediction.
        PROCEDURE generate_forecast IS
        v_user_id       app_users.user_id%TYPE;
        v_role          app_users.role_code%TYPE;
        v_days_tested   NUMBER;
        v_previous_mae  NUMBER;
        v_moving_mae    NUMBER;
        v_forecast_date engagement_forecasts.forecast_date%TYPE;
        v_method        engagement_forecasts.method_name%TYPE;
        v_prediction    engagement_forecasts.predicted_engagement%TYPE;
        v_error         engagement_forecasts.mean_absolute_error%TYPE;
        v_forecast_id   engagement_forecasts.forecast_id%TYPE;
    BEGIN
        v_role := current_role;

        SELECT user_id
        INTO v_user_id
        FROM app_users
        WHERE oracle_username = SYS_CONTEXT('USERENV', 'SESSION_USER');

        IF v_role <> 'ANALYST' THEN
            RAISE_APPLICATION_ERROR(-20011, 'Only analysts can generate forecasts.');
        END IF;

        compare_methods(v_days_tested, v_previous_mae, v_moving_mae);

        SELECT TRUNC(MAX(posted_at)) + 1
        INTO v_forecast_date
        FROM tweets;

        -- Choose the method with the lower error. Use previous day on a tie.
        IF v_previous_mae <= v_moving_mae THEN
            v_method := 'PREVIOUS_DAY';
            v_error := v_previous_mae;

            SELECT AVG(engagement_score)
            INTO v_prediction
            FROM tweets
            WHERE TRUNC(posted_at) = v_forecast_date - 1;
        ELSE
            v_method := 'THREE_DAY_AVERAGE';
            v_error := v_moving_mae;

            SELECT COUNT(*), AVG(daily_avg)
            INTO v_days_tested, v_prediction
            FROM (
                SELECT AVG(engagement_score) AS daily_avg
                FROM tweets
                WHERE posted_at >= v_forecast_date - 3
                  AND posted_at < v_forecast_date
                GROUP BY TRUNC(posted_at)
            );

            IF v_days_tested <> 3 THEN
                RAISE_APPLICATION_ERROR(
                    -20031, 'The three-day method needs data for the last three days.'
                );
            END IF;
        END IF;

        -- Saving the forecast also lets the alert trigger check its value.
        INSERT INTO engagement_forecasts (
            generated_by, forecast_date, method_name,
            predicted_engagement, mean_absolute_error
        ) VALUES (
            v_user_id, v_forecast_date, v_method, v_prediction, v_error
        )
        RETURNING forecast_id INTO v_forecast_id;

        INSERT INTO audit_log (
            actor_username, action_name, record_reference, change_details
        ) VALUES (
            SYS_CONTEXT('USERENV', 'SESSION_USER'),
            'GENERATE_FORECAST',
            'Forecast ' || v_forecast_id,
            'Method: ' || v_method || ', predicted: ' || ROUND(v_prediction, 4)
        );

        DBMS_OUTPUT.PUT_LINE('Forecast ID: ' || v_forecast_id);
        DBMS_OUTPUT.PUT_LINE('Date: ' || TO_CHAR(v_forecast_date, 'YYYY-MM-DD'));
        DBMS_OUTPUT.PUT_LINE('Method: ' || v_method);
        DBMS_OUTPUT.PUT_LINE('Predicted interactions per tweet: '
                             || TO_CHAR(v_prediction, 'FM999990.00'));
        DBMS_OUTPUT.PUT_LINE('MAE: ' || TO_CHAR(v_error, 'FM999990.0000'));
    END generate_forecast;

        -- Show saved forecasts and their alerts for an authorized user.
    PROCEDURE show_forecasts IS
        v_found BOOLEAN := FALSE;
    BEGIN
        check_report_access;

        FOR forecast_row IN (
            SELECT f.forecast_id, f.forecast_date, f.method_name,
                   f.predicted_engagement, a.alert_message
            FROM engagement_forecasts f
            LEFT JOIN forecast_alerts a ON a.forecast_id = f.forecast_id
            ORDER BY f.forecast_id DESC
            FETCH FIRST 10 ROWS ONLY
        ) LOOP
            v_found := TRUE;

            DBMS_OUTPUT.PUT_LINE(
                'Forecast ' || forecast_row.forecast_id
                || ' | Date: ' || TO_CHAR(forecast_row.forecast_date, 'YYYY-MM-DD')
                || ' | Method: ' || forecast_row.method_name
                || ' | Predicted interactions per tweet: '
                || TO_CHAR(forecast_row.predicted_engagement, 'FM999990.00')
                || ' | Alert: ' || NVL(forecast_row.alert_message, 'None')
            );
        END LOOP;

        IF NOT v_found THEN
            DBMS_OUTPUT.PUT_LINE('No forecasts have been saved.');
        END IF;
    END show_forecasts;

END report_pkg;
/

SHOW ERRORS PACKAGE BODY report_pkg
