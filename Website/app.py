
import os
import json
import urllib.request
import oracledb


from flask import (
    Flask, render_template, request,
    redirect, url_for, flash, session, jsonify
)

from oracledb import cursor
from werkzeug.security import (
    generate_password_hash,
    check_password_hash
)

from dotenv import load_dotenv
from database import get_connection
from functools import wraps


load_dotenv()

app = Flask(__name__)
app.config["SECRET_KEY"] = os.getenv("SECRET_KEY")

if not app.config["SECRET_KEY"]:
    raise RuntimeError("SECRET_KEY is missing from the .env file.")

def login_required(view):
    @wraps(view)
    def wrapped_view(*args, **kwargs):
        if "user_id" not in session:
            flash("Please sign in to continue.", "error")
            return redirect(url_for("login"))
        return view(*args, **kwargs)
    return wrapped_view


def role_required(required_role):
    def decorator(view):
        @wraps(view)
        def wrapped_view(*args, **kwargs):
            if "user_id" not in session:
                flash("Please sign in to continue.", "error")
                return redirect(url_for("login"))

            if session.get("role") != required_role:
                flash("You are not authorised to view that page.", "error")
                return redirect(url_for("home"))

            return view(*args, **kwargs)
        return wrapped_view
    return decorator


def rows_as_dicts(cursor):
    columns = [column[0].lower() for column in cursor.description]
    return [dict(zip(columns, row)) for row in cursor.fetchall()]

# HOME PAGE

@app.route("/")
def home():

    connection = None
    cursor = None

    try:
        connection = get_connection()
        cursor = connection.cursor()

        # TOTAL SURVEY RECORDS
        cursor.execute("""
            SELECT COUNT(*)
            FROM SM_NISR_RAW
        """)
        total_records = cursor.fetchone()[0]

        # EMPLOYMENT STATUS
        cursor.execute("""
            SELECT EMPLOYMENT_STATUS, RECORD_COUNT
            FROM VW_SM_EMPLOYMENT_ANALYSIS
            ORDER BY EMPLOYMENT_STATUS
        """)
        employment_rows = cursor.fetchall()

        employment_labels = [
            str(row[0]) for row in employment_rows
        ]
        employment_values = [
            int(row[1]) for row in employment_rows
        ]

        # EDUCATION ANALYSIS
        cursor.execute("""
            SELECT EDUCATION_LEVEL, RECORD_COUNT
            FROM VW_SM_EDUCATION_ANALYSIS
            ORDER BY EDUCATION_LEVEL
        """)
        education_rows = cursor.fetchall()

        education_labels = [
            str(row[0]) for row in education_rows
        ]
        education_values = [
            int(row[1]) for row in education_rows
        ]

        # HISTORICAL LABOUR-MARKET TREND
        cursor.execute("""
            SELECT TREND_YEAR, UNEMPLOYMENT_RATE
            FROM SM_LABOUR_TREND
            ORDER BY TREND_YEAR
        """)
        trend_rows = cursor.fetchall()

        trend_years = [int(row[0]) for row in trend_rows]
        trend_rates = [float(row[1]) for row in trend_rows]

        # EMPLOYMENT FORECAST
        cursor.execute("""
            SELECT FORECAST_YEAR, METHOD_NAME, FORECAST_RATE, MAE
            FROM VW_SM_FORECAST
            WHERE FORECAST_YEAR = 2026
            ORDER BY METHOD_NAME
        """)
        forecast_rows = cursor.fetchall()

        forecast_data = [
            {
                "year": int(row[0]),
                "method": str(row[1]),
                "rate": float(row[2]),
                "mae": float(row[3]) if row[3] is not None else None
            }
            for row in forecast_rows
        ]

        # MOST COMMON SKILLS GAPS
        cursor.execute("""
            SELECT SKILL_NAME, COUNT(DISTINCT GAP_ID) AS GAP_COUNT
            FROM VW_SM_SKILLS_TRAINING
            WHERE SKILL_NAME IS NOT NULL
            GROUP BY SKILL_NAME
            ORDER BY GAP_COUNT DESC
            FETCH FIRST 10 ROWS ONLY
        """)
        skills_rows = cursor.fetchall()

        skills_labels = [
            str(row[0]) for row in skills_rows
        ]
        skills_values = [
            int(row[1]) for row in skills_rows
        ]

        return render_template(
            "index.html",
            total_records=total_records,
            employment_labels=employment_labels,
            employment_values=employment_values,
            education_labels=education_labels,
            education_values=education_values,
            trend_years=trend_years,
            trend_rates=trend_rates,
            forecast_data=forecast_data,
            skills_labels=skills_labels,
            skills_values=skills_values
        )

    except Exception:
        app.logger.exception("Homepage analytics error")

        return render_template(
            "index.html",
            total_records=0,
            employment_labels=[],
            employment_values=[],
            education_labels=[],
            education_values=[],
            trend_years=[],
            trend_rates=[],
            forecast_data=[],
            skills_labels=[],
            skills_values=[]
        )

    finally:
        if cursor:
            cursor.close()

        if connection:
            connection.close()



# REGISTRATION PAGE
@app.route("/register", methods=["GET", "POST"])
def register():

    if request.method == "POST":

        full_name = request.form.get("full_name", "").strip()
        email = request.form.get("email", "").strip().lower()
        phone_number = request.form.get("phone_number", "").strip()
        role_name = request.form.get("role_name", "").strip().upper()
        company_name = request.form.get("company_name", "").strip()

        password = request.form.get("password", "")
        confirm_password = request.form.get("confirm_password", "")

        # Basic validation
        if not full_name or not email or not password:
            flash("Please complete all required fields.", "error")
            return redirect(url_for("register"))

        if len(full_name) > 100 or len(email) > 120:
            flash("Your name or email address is too long.", "error")
            return redirect(url_for("register"))

        if len(phone_number) > 20:
            flash("Your phone number is too long.", "error")
            return redirect(url_for("register"))

        if role_name not in ("JOBSEEKER", "EMPLOYER"):
            flash("Please select a valid account type.", "error")
            return redirect(url_for("register"))

        if role_name == "EMPLOYER" and not company_name:
            flash("Please enter your company name.", "error")
            return redirect(url_for("register"))

        if len(company_name) > 150:
            flash("Your company name is too long.", "error")
            return redirect(url_for("register"))

        if len(password) < 8:
            flash("Your password must contain at least 8 characters.", "error")
            return redirect(url_for("register"))

        if password != confirm_password:
            flash("Your passwords do not match.", "error")
            return redirect(url_for("register"))

        # Hash the password before sending it to Oracle
        password_hash = generate_password_hash(password)

        connection = None

        try:
            connection = get_connection()
            cursor = connection.cursor()

            user_id = cursor.var(oracledb.NUMBER)

            cursor.callproc(
                "SM_REGISTRATION_PKG.REGISTER_ACCOUNT",
                [
                    full_name,
                    email,
                    password_hash,
                    phone_number or None,
                    role_name,
                    company_name or None,
                    user_id
                ]
            )

            new_user_id = user_id.getvalue()

            # Commit only after successful registration
            connection.commit()

            app.logger.info(
                "New account registered. User ID: %s",
                new_user_id
            )

            flash(
                "Your account has been created successfully. Please sign in.",
                "success"
            )

            return redirect(url_for("login"))

        except oracledb.DatabaseError as error:

            if connection:
                connection.rollback()

            error_text = str(error)

            app.logger.exception("Registration database error")

            if "ORA-00001" in error_text:
                flash(
                    "This email address is already registered.",
                    "error"
                )
            else:
                flash(
                    "Registration could not be completed. Please check your details and try again.",
                    "error"
                )

        except Exception:

            if connection:
                connection.rollback()

            app.logger.exception("Registration error")

            flash(
                "Something went wrong. Please try again.",
                "error"
            )

        finally:
            if connection:
                connection.close()

        return redirect(url_for("register"))

    return render_template("register.html")



# LOGIN PAGE
@app.route("/login", methods=["GET", "POST"])
def login():

    if request.method == "POST":

        email = request.form.get("email", "").strip().lower()
        password = request.form.get("password", "")

        if not email or not password:
            flash("Please enter your email and password.", "error")
            return redirect(url_for("login"))

        connection = None

        try:
            connection = get_connection()
            cursor = connection.cursor()

            cursor.execute(
                """
                SELECT
                    u.USER_ID,
                    u.FULL_NAME,
                    u.PASSWORD_HASH,
                    r.ROLE_NAME
                FROM SM_USERS u
                JOIN SM_ROLES r
                    ON r.ROLE_ID = u.ROLE_ID
                WHERE LOWER(u.EMAIL) = :email
                  AND u.ACCOUNT_STATUS = 'ACTIVE'
                """,
                {"email": email}
            )

            user = cursor.fetchone()

            if user and check_password_hash(user[2], password):

                # Start a fresh authenticated session
                session.clear()
                session["user_id"] = int(user[0])
                session["full_name"] = user[1]
                session["role"] = user[3]

                flash(
                    f"Welcome back, {user[1]}!",
                    "success"
                )

                # Redirect according to account role
                if user[3] == "JOBSEEKER":
                    return redirect(url_for("jobseeker_dashboard"))

                elif user[3] == "EMPLOYER":
                    return redirect(url_for("employer_dashboard"))

                elif user[3] == "ADMIN":
                    return redirect(url_for("admin_dashboard"))

                elif user[3] == "ANALYST":
                    return redirect(url_for("analyst_dashboard"))

                else:
                   return redirect(url_for("home"))

            flash("Invalid email or password.", "error")

        except Exception:

            app.logger.exception("Login error")

            flash(
                "We could not complete your sign-in. Please try again.",
                "error"
            )

        finally:
            if connection:
                connection.close()

        return redirect(url_for("login"))

    return render_template("login.html")



# =========================================================
# JOBSEEKER PROFILE
# =========================================================

@app.route("/jobseeker/profile", methods=["GET", "POST"])
@login_required
@role_required("JOBSEEKER")
def jobseeker_profile():

    connection = None

    try:
        connection = get_connection()
        cursor = connection.cursor()

        if request.method == "POST":

            education = request.form.get("education_level", "").strip()
            experience = float(request.form.get("years_experience", "0"))
            location = request.form.get("location", "").strip()
            summary = request.form.get("profile_summary", "").strip()

            if experience < 0:
                flash("Experience cannot be negative.", "error")
                return redirect(url_for("jobseeker_profile"))

            cursor.execute("""
                UPDATE SM_JOBSEEKERS
                SET EDUCATION_LEVEL = :p_education,
                    YEARS_EXPERIENCE = :p_experience,
                    LOCATION = :p_location,
                    PROFILE_SUMMARY = :p_summary,
                    PROFILE_COMPLETED = 'Y'
                WHERE USER_ID = :p_user_id
            """, {
                "p_education": education or None,
                "p_experience": experience,
                "p_location": location or None,
                "p_summary": summary or None,
                "p_user_id": session["user_id"]
            })

            connection.commit()
            flash("Profile updated successfully.", "success")
            return redirect(url_for("jobseeker_dashboard"))

        cursor.execute("""
            SELECT EDUCATION_LEVEL, YEARS_EXPERIENCE,
                   LOCATION, PROFILE_SUMMARY
            FROM SM_JOBSEEKERS
            WHERE USER_ID = :p_user_id
        """, {"p_user_id": session["user_id"]})

        row = cursor.fetchone()

        if not row:
            flash("Jobseeker profile not found.", "error")
            return redirect(url_for("home"))

        profile = {
            "education_level": row[0],
            "years_experience": row[1],
            "location": row[2],
            "profile_summary": row[3]
        }

        return render_template("edit_profile.html", profile=profile)

    except Exception:
        if connection:
            connection.rollback()

        app.logger.exception("Profile error")
        flash("Could not load your profile.", "error")
        return redirect(url_for("home"))

    finally:
        if connection:
            connection.close()


# =========================================================
# JOBSEEKER DASHBOARD
# =========================================================


@app.route("/jobseeker/apply/<int:job_id>", methods=["POST"])
@login_required
@role_required("JOBSEEKER")
def apply_job(job_id):
    connection = None
    cursor = None

    try:
        connection = get_connection()
        cursor = connection.cursor()

        # Find the jobseeker profile
        cursor.execute("""
            SELECT JOBSEEKER_ID
            FROM SM_JOBSEEKERS
            WHERE USER_ID = :user_id
        """, {"user_id": session["user_id"]})

        seeker = cursor.fetchone()

        if not seeker:
            flash("Please complete your jobseeker profile first.", "error")
            return redirect(url_for("jobseeker_dashboard"))

        jobseeker_id = seeker[0]

        # Check that the job is available
        cursor.execute("""
            SELECT JOB_ID
            FROM SM_JOBS
            WHERE JOB_ID = :job_id
              AND JOB_STATUS = 'PUBLISHED'
              AND (CLOSING_DATE IS NULL OR CLOSING_DATE >= TRUNC(SYSDATE))
        """, {"job_id": job_id})

        if not cursor.fetchone():
            flash("This job is no longer available.", "error")
            return redirect(url_for("jobseeker_dashboard"))

        # Prevent duplicate applications
        cursor.execute("""
            SELECT APPLICATION_ID
            FROM SM_APPLICATIONS
            WHERE JOB_ID = :job_id
              AND JOBSEEKER_ID = :jobseeker_id
        """, {
            "job_id": job_id,
            "jobseeker_id": jobseeker_id
        })

        if cursor.fetchone():
            flash("You have already applied for this job.", "error")
            return redirect(url_for("jobseeker_dashboard"))

        # Save the application
        cursor.execute("""
            INSERT INTO SM_APPLICATIONS (
                JOB_ID,
                JOBSEEKER_ID,
                APPLICATION_DATE,
                APPLICATION_STATUS
            )
            VALUES (
                :job_id,
                :jobseeker_id,
                SYSTIMESTAMP,
                'SUBMITTED'
            )
        """, {
            "job_id": job_id,
            "jobseeker_id": jobseeker_id
        })

        connection.commit()
        flash("Your application was submitted successfully!", "success")

    except Exception:
        if connection:
            connection.rollback()
        app.logger.exception("Job application error")
        flash("We could not submit your application. Please try again.", "error")

    finally:
        if cursor:
            cursor.close()
        if connection:
            connection.close()

    return redirect(url_for("jobseeker_dashboard"))


@app.route("/jobseeker/dashboard")
@login_required
@role_required("JOBSEEKER")
def jobseeker_dashboard():

    connection = None

    try:
        connection = get_connection()
        cursor = connection.cursor()

        # Get jobseeker profile
        cursor.execute("""
            SELECT JOBSEEKER_ID,
                   EDUCATION_LEVEL,
                   YEARS_EXPERIENCE,
                   LOCATION,
                   PROFILE_SUMMARY,
                   PROFILE_COMPLETED
            FROM SM_JOBSEEKERS
            WHERE USER_ID = :p_user_id
        """, {"p_user_id": session["user_id"]})

        row = cursor.fetchone()

        if not row:
            flash("Your profile could not be found.", "error")
            return redirect(url_for("home"))

        profile = {
            "jobseeker_id": row[0],
            "education_level": row[1],
            "years_experience": row[2],
            "location": row[3],
            "profile_summary": row[4],
            "profile_completed": row[5]
        }

        jid = profile["jobseeker_id"]

        # Count applications
        cursor.execute("""
            SELECT COUNT(*)
            FROM SM_APPLICATIONS
            WHERE JOBSEEKER_ID = :p_jid
        """, {"p_jid": jid})
        application_count = cursor.fetchone()[0]

        # Count matches
        cursor.execute("""
            SELECT COUNT(*)
            FROM SM_MATCH_RESULTS
            WHERE JOBSEEKER_ID = :p_jid
        """, {"p_jid": jid})
        match_count = cursor.fetchone()[0]

        # Count skills
        cursor.execute("""
            SELECT COUNT(*)
            FROM SM_SEEKER_SKILLS
            WHERE JOBSEEKER_ID = :p_jid
        """, {"p_jid": jid})
        skill_count = cursor.fetchone()[0]

        # Show recent jobs
        cursor.execute("""
            SELECT JOB_TITLE,
                   LOCATION,
                   EMPLOYMENT_TYPE,
                   POSTED_DATE,
                   JOB_ID
            FROM SM_JOBS
            ORDER BY POSTED_DATE DESC NULLS LAST
            FETCH FIRST 5 ROWS ONLY
        """)
        recent_jobs = rows_as_dicts(cursor)

        # Show matching jobs
        cursor.execute("""
            SELECT j.JOB_TITLE,
                   e.COMPANY_NAME,
                   m.TOTAL_MATCH_SCORE,
                   m.MATCH_DATE,
                   m.JOB_ID
            FROM SM_MATCH_RESULTS m
            JOIN SM_JOBS j
                ON j.JOB_ID = m.JOB_ID
            JOIN SM_EMPLOYERS e
                ON e.EMPLOYER_ID = j.EMPLOYER_ID
            WHERE m.JOBSEEKER_ID = :p_jid
            ORDER BY m.TOTAL_MATCH_SCORE DESC
            FETCH FIRST 5 ROWS ONLY
        """, {"p_jid": jid})

        matches = rows_as_dicts(cursor)

        # Additional dashboard sections
        cursor.execute("""
            SELECT s.SKILL_ID,
                   s.SKILL_NAME,
                   ss.PROFICIENCY_LEVEL,
                   ss.YEARS_USED,
                   ss.SEEKER_SKILL_ID
            FROM SM_SEEKER_SKILLS ss
            JOIN SM_SKILLS s
                ON s.SKILL_ID = ss.SKILL_ID
            WHERE ss.JOBSEEKER_ID = :p_jid
            ORDER BY s.SKILL_NAME
        """, {"p_jid": jid})

        skills = rows_as_dicts(cursor)

        cursor.execute("""
            SELECT SKILL_ID, SKILL_NAME, SKILL_CATEGORY
            FROM SM_SKILLS
            ORDER BY SKILL_NAME
        """)

        available_skills = rows_as_dicts(cursor)

        cursor.execute("""
            SELECT a.APPLICATION_ID,
                   j.JOB_TITLE,
                   e.COMPANY_NAME,
                   a.APPLICATION_DATE,
                   a.APPLICATION_STATUS
            FROM SM_APPLICATIONS a
            JOIN SM_JOBS j ON j.JOB_ID = a.JOB_ID
            JOIN SM_EMPLOYERS e ON e.EMPLOYER_ID = j.EMPLOYER_ID
            WHERE a.JOBSEEKER_ID = :p_jid
            ORDER BY a.APPLICATION_DATE DESC
        """, {"p_jid": jid})

        applications = rows_as_dicts(cursor)

        cursor.execute("""
            SELECT s.SKILL_NAME,
                   g.GAP_DESCRIPTION,
                   g.GAP_STATUS,
                   t.TRAINING_TITLE,
                   t.PROVIDER,
                   t.TRAINING_URL
            FROM SM_SKILLS_GAP g
            JOIN SM_MATCH_RESULTS m ON m.MATCH_ID = g.MATCH_ID
            JOIN SM_SKILLS s ON s.SKILL_ID = g.SKILL_ID
            LEFT JOIN SM_TRAINING t ON t.SKILL_ID = g.SKILL_ID
            WHERE m.JOBSEEKER_ID = :p_jid
        """, {"p_jid": jid})

        training = rows_as_dicts(cursor)

        return render_template(
            "jobseeker_dashboard.html",
            profile=profile,
            application_count=application_count,
            match_count=match_count,
            skill_count=skill_count,
            recent_jobs=recent_jobs,
            matches=matches,
            skills=skills,
            available_skills=available_skills,
            applications=applications,
            training=training
        )

    except Exception:
        app.logger.exception("Jobseeker dashboard error")
        flash("We could not load your dashboard.", "error")
        return redirect(url_for("home"))

    finally:
        if connection:
            connection.close()


@app.route("/jobseeker/skills/add", methods=["POST"])
@login_required
@role_required("JOBSEEKER")
def add_jobseeker_skill():
    connection = None
    cursor = None

    try:
        skill_id = int(request.form.get("skill_id"))
        proficiency = request.form.get("proficiency_level", "").upper()
        years_used = float(request.form.get("years_used", 0))

        if proficiency not in ("BEGINNER", "INTERMEDIATE", "ADVANCED", "EXPERT"):
            raise ValueError("Please select a valid proficiency level.")

        if years_used < 0:
            raise ValueError("Years used cannot be negative.")

        connection = get_connection()
        cursor = connection.cursor()

        cursor.execute("""
            SELECT JOBSEEKER_ID
            FROM SM_JOBSEEKERS
            WHERE USER_ID = :user_id
        """, {"user_id": session["user_id"]})

        row = cursor.fetchone()

        if not row:
            flash("Jobseeker profile not found.", "error")
            return redirect(url_for("jobseeker_dashboard"))

        jid = row[0]

        cursor.execute("""
            SELECT COUNT(*)
            FROM SM_SEEKER_SKILLS
            WHERE JOBSEEKER_ID = :jid
              AND SKILL_ID = :skill_id
        """, {"jid": jid, "skill_id": skill_id})

        if cursor.fetchone()[0] > 0:
            flash("You have already added this skill.", "error")
            return redirect(url_for("jobseeker_dashboard"))

        cursor.execute("""
            INSERT INTO SM_SEEKER_SKILLS (
                JOBSEEKER_ID,
                SKILL_ID,
                PROFICIENCY_LEVEL,
                YEARS_USED
            )
            VALUES (
                :jid,
                :skill_id,
                :proficiency,
                :years_used
            )
        """, {
            "jid": jid,
            "skill_id": skill_id,
            "proficiency": proficiency,
            "years_used": years_used
        })

        connection.commit()
        flash("Your skill has been added successfully!", "success")

    except (ValueError, TypeError):
        if connection:
            connection.rollback()
        flash("Please enter valid skill information.", "error")

    except Exception:
        if connection:
            connection.rollback()
        app.logger.exception("Add jobseeker skill error")
        flash("Could not add your skill.", "error")

    finally:
        if cursor:
            cursor.close()
        if connection:
            connection.close()

    return redirect(url_for("jobseeker_dashboard"))



@app.route("/jobseeker/matches/calculate", methods=["POST"])
@login_required
@role_required("JOBSEEKER")
def calculate_jobseeker_matches():
    connection = None
    cursor = None

    try:
        connection = get_connection()
        cursor = connection.cursor()

        # Identify the authenticated Flask user to Oracle
        cursor.execute("""
            BEGIN
                DBMS_SESSION.SET_IDENTIFIER(:user_id);
            END;
        """, {"user_id": str(session["user_id"])})

        # Get the jobseeker ID
        cursor.execute("""
            SELECT JOBSEEKER_ID
            FROM SM_JOBSEEKERS
            WHERE USER_ID = :user_id
        """, {"user_id": session["user_id"]})

        row = cursor.fetchone()

        if not row:
            flash("Jobseeker profile not found.", "error")
            return redirect(url_for("jobseeker_dashboard"))

        jid = row[0]

        # Find published jobs with required skills
        cursor.execute("""
            SELECT JOB_ID
            FROM SM_JOBS
            WHERE JOB_STATUS = 'PUBLISHED'
              AND CLOSING_DATE >= TRUNC(SYSDATE)
              AND EXISTS (
                  SELECT 1
                  FROM SM_JOB_REQUIRED_SKILLS r
                  WHERE r.JOB_ID = SM_JOBS.JOB_ID
                    AND r.IS_REQUIRED = 'Y'
              )
        """)

        job_ids = [row[0] for row in cursor.fetchall()]

        successful = 0
        skipped = 0

        # Calculate matches for eligible jobs
        for job_id in job_ids:
            try:
                cursor.callproc(
                    "SM_MATCHING_PKG.CALCULATE_MATCH",
                    [jid, job_id]
                )
                successful += 1

            except Exception:
                skipped += 1
                app.logger.exception(
                    "Could not calculate match for job %s", job_id
                )

        connection.commit()

        if successful:
            flash(
                f"Matching completed! {successful} job matches calculated.",
                "success"
            )
        else:
            flash(
                "No matches could be calculated. Check the application logs.",
                "error"
            )

        if skipped:
            flash(
                f"{skipped} jobs could not be matched. Check the application logs.",
                "error"
            )

    except Exception:
        if connection:
            connection.rollback()

        app.logger.exception("Calculate job matches error")
        flash("Could not calculate job matches.", "error")

    finally:
        if cursor:
            cursor.close()

        if connection:
            connection.close()

    return redirect(url_for("jobseeker_dashboard"))


@app.route("/employer/jobs/create", methods=["POST"])
@login_required
@role_required("EMPLOYER")
def create_job():
    connection = None
    cursor = None

    try:
        job_title = request.form.get("job_title", "").strip()
        job_description = request.form.get("job_description", "").strip()
        education = request.form.get("education_required", "").strip()
        experience = request.form.get("experience_required", "").strip()
        location = request.form.get("location", "").strip()
        employment_type = request.form.get("employment_type", "").strip()
        closing_date = request.form.get("closing_date", "").strip()
        salary_min = request.form.get("salary_min", "").strip()
        salary_max = request.form.get("salary_max", "").strip()

        if not job_title or not job_description:
            flash("Job title and description are required.", "error")
            return redirect(url_for("employer_dashboard"))

        if len(job_title) > 150 or len(job_description) > 1000:
            flash("The job title or description is too long.", "error")
            return redirect(url_for("employer_dashboard"))

        experience_value = float(experience) if experience else None
        min_value = float(salary_min) if salary_min else None
        max_value = float(salary_max) if salary_max else None

        if experience_value is not None and experience_value < 0:
            raise ValueError("Experience cannot be negative.")

        if (min_value is None) != (max_value is None):
            raise ValueError("Enter both minimum and maximum salary.")

        if min_value is not None:
            if min_value < 0 or max_value < min_value:
                raise ValueError("Please enter a valid salary range.")

        connection = get_connection()
        cursor = connection.cursor()

        cursor.execute("""
            SELECT EMPLOYER_ID
            FROM SM_EMPLOYERS
            WHERE USER_ID = :user_id
        """, {"user_id": session["user_id"]})

        employer_row = cursor.fetchone()

        if not employer_row:
            flash("Your employer profile could not be found.", "error")
            return redirect(url_for("employer_dashboard"))

        employer_id = employer_row[0]

        cursor.execute("""
            INSERT INTO SM_JOBS (
                EMPLOYER_ID,
                JOB_TITLE,
                JOB_DESCRIPTION,
                EDUCATION_REQUIRED,
                EXPERIENCE_REQUIRED,
                LOCATION,
                EMPLOYMENT_TYPE,
                POSTED_DATE,
                CLOSING_DATE,
                JOB_STATUS,
                SALARY_MIN,
                SALARY_MAX
            )
            VALUES (
                :employer_id,
                :job_title,
                :job_description,
                :education,
                :experience,
                :location,
                :employment_type,
                SYSDATE,
                TO_DATE(:closing_date, 'YYYY-MM-DD'),
                'PUBLISHED',
                :salary_min,
                :salary_max
            )
        """, {
            "employer_id": employer_id,
            "job_title": job_title,
            "job_description": job_description,
            "education": education or None,
            "experience": experience_value,
            "location": location or None,
            "employment_type": employment_type or None,
            "closing_date": closing_date or None,
            "salary_min": min_value,
            "salary_max": max_value
        })

        connection.commit()
        flash("Your job has been published successfully!", "success")

    except ValueError as e:
        if connection:
            connection.rollback()
        flash(str(e), "error")

    except Exception:
        if connection:
            connection.rollback()
        app.logger.exception("Job posting error")
        flash("We could not publish your job. Please try again.", "error")

    finally:
        if cursor:
            cursor.close()
        if connection:
            connection.close()

    return redirect(url_for("employer_dashboard"))


@app.route("/employer/dashboard")
@login_required
@role_required("EMPLOYER")
def employer_dashboard():

    connection = None

    try:
        connection = get_connection()
        cursor = connection.cursor()

        cursor.execute("""
            SELECT EMPLOYER_ID, COMPANY_NAME, INDUSTRY,
                   COMPANY_LOCATION, COMPANY_DESCRIPTION
            FROM SM_EMPLOYERS
            WHERE USER_ID = :user_id
        """, {"user_id": session["user_id"]})

        employer_row = cursor.fetchone()

        if not employer_row:
            flash("Your employer profile could not be found.", "error")
            return redirect(url_for("home"))

        employer = {
            "employer_id": employer_row[0],
            "company_name": employer_row[1],
            "industry": employer_row[2],
            "location": employer_row[3],
            "description": employer_row[4]
        }

        employer_id = employer["employer_id"]

        cursor.execute("""
            SELECT COUNT(*)
            FROM SM_JOBS
            WHERE EMPLOYER_ID = :employer_id
        """, {"employer_id": employer_id})
        job_count = cursor.fetchone()[0]

        cursor.execute("""
            SELECT COUNT(*)
            FROM SM_APPLICATIONS a
            JOIN SM_JOBS j ON j.JOB_ID = a.JOB_ID
            WHERE j.EMPLOYER_ID = :employer_id
        """, {"employer_id": employer_id})
        application_count = cursor.fetchone()[0]

        cursor.execute("""
            SELECT JOB_ID, JOB_TITLE, LOCATION,
                   EMPLOYMENT_TYPE, JOB_STATUS, POSTED_DATE
            FROM SM_JOBS
            WHERE EMPLOYER_ID = :employer_id
            ORDER BY POSTED_DATE DESC
        """, {"employer_id": employer_id})
        jobs = rows_as_dicts(cursor)

       # Get applications submitted to this employer's jobs
        cursor.execute("""
            SELECT
                a.APPLICATION_ID,
                u.FULL_NAME,
                u.EMAIL,
                u.PHONE_NUMBER,
                j.JOB_TITLE,
                a.APPLICATION_DATE,
                a.APPLICATION_STATUS
            FROM SM_APPLICATIONS a
            JOIN SM_JOBS j
                ON j.JOB_ID = a.JOB_ID
            JOIN SM_JOBSEEKERS js
                ON js.JOBSEEKER_ID = a.JOBSEEKER_ID
            JOIN SM_USERS u
                ON u.USER_ID = js.USER_ID
            WHERE j.EMPLOYER_ID = :employer_id
            ORDER BY a.APPLICATION_DATE DESC
        """, {"employer_id": employer_id})

        applications = rows_as_dicts(cursor)

        return render_template(
             "employer_dashboard.html",
            employer=employer,
            job_count=job_count,
            application_count=application_count,
            jobs=jobs,
            applications=applications
        )

    except Exception:
        app.logger.exception("Employer dashboard error")
        flash("We could not load your dashboard.", "error")
        return redirect(url_for("home"))

    finally:
        if connection:
            connection.close()


@app.route("/employer/profile", methods=["GET", "POST"])
@login_required
@role_required("EMPLOYER")
def employer_profile():
    connection = get_connection()
    cursor = connection.cursor()

    try:
        if request.method == "POST":
            company_name = request.form.get("company_name", "").strip()
            industry = request.form.get("industry", "").strip()
            company_location = request.form.get("company_location", "").strip()
            company_description = request.form.get("company_description", "").strip()

            if not company_name:
                flash("Company name is required.", "error")
                return redirect(url_for("employer_profile"))

            cursor.execute("""
                UPDATE SM_EMPLOYERS
                SET COMPANY_NAME = :company_name,
                    INDUSTRY = :industry,
                    COMPANY_LOCATION = :company_location,
                    COMPANY_DESCRIPTION = :company_description
                WHERE USER_ID = :user_id
            """, {
                "company_name": company_name,
                "industry": industry,
                "company_location": company_location,
                "company_description": company_description,
                "user_id": session["user_id"]
            })

            connection.commit()
            flash("Company profile updated successfully!", "success")
            return redirect(url_for("employer_dashboard"))

        cursor.execute("""
            SELECT COMPANY_NAME, INDUSTRY, COMPANY_LOCATION,
                   COMPANY_DESCRIPTION
            FROM SM_EMPLOYERS
            WHERE USER_ID = :user_id
        """, {"user_id": session["user_id"]})

        columns = [col[0] for col in cursor.description]
        profile = dict(zip(columns, cursor.fetchone() or [None] * len(columns)))

        return render_template("employer_profile.html", profile=profile)

    except Exception as e:
        connection.rollback()
        print("Employer profile error:", e)
        flash("Could not update company profile.", "error")
        return redirect(url_for("employer_dashboard"))

    finally:
        cursor.close()
        connection.close()


# =====================================================
# ANALYST DASHBOARD
# =====================================================

@app.route("/analyst/dashboard")
@login_required
@role_required("ANALYST")
def analyst_dashboard():

    connection = None
    cursor = None

    try:
        connection = get_connection()
        cursor = connection.cursor()

        # TOTAL SURVEY RECORDS
        cursor.execute("""
            SELECT COUNT(*)
            FROM SM_LFS_RECORDS
        """)
        total_records = cursor.fetchone()[0]

        # EMPLOYMENT STATUS ANALYSIS
        cursor.execute("""
            SELECT EMPLOYMENT_STATUS, RECORD_COUNT
            FROM VW_SM_EMPLOYMENT_ANALYSIS
            ORDER BY EMPLOYMENT_STATUS
        """)

        employment_rows = cursor.fetchall()

        employment_labels = [
            str(row[0]) for row in employment_rows
        ]

        employment_values = [
            int(row[1]) for row in employment_rows
        ]

        # Include missing employment status
        cursor.execute("""
            SELECT COUNT(*)
            FROM SM_LFS_RECORDS
            WHERE EMPLOYMENT_STATUS IS NULL
        """)

        missing_employment = cursor.fetchone()[0]

        if missing_employment > 0:
            employment_labels.append("Missing")
            employment_values.append(int(missing_employment))

        employment_total = sum(
            value for label, value in zip(employment_labels, employment_values)
            if label != "Missing"
        )

        # VALID EMPLOYMENT RECORDS
        cursor.execute("""
            SELECT COUNT(*)
            FROM SM_LFS_RECORDS
            WHERE EMPLOYMENT_STATUS IS NOT NULL
        """)
        employment_total = cursor.fetchone()[0]

        # EDUCATION ANALYSIS
        cursor.execute("""
            SELECT EDUCATION_LEVEL, RECORD_COUNT
            FROM VW_SM_EDUCATION_ANALYSIS
            ORDER BY EDUCATION_LEVEL
        """)

        education_rows = cursor.fetchall()

        education_labels = [
            str(row[0]) for row in education_rows
        ]

        education_values = [
            int(row[1]) for row in education_rows
        ]

        # Include missing education values
        cursor.execute("""
            SELECT COUNT(*)
            FROM SM_LFS_RECORDS
            WHERE EDUCATION_LEVEL IS NULL
        """)

        missing_education = cursor.fetchone()[0]

        if missing_education > 0:
            education_labels.append("Missing")
            education_values.append(int(missing_education))

        education_total = sum(
            value for label, value in zip(education_labels, education_values)
            if label != "Missing"
        )

        # VALID EDUCATION RECORDS
        cursor.execute("""
            SELECT COUNT(*)
            FROM SM_LFS_RECORDS
            WHERE EDUCATION_LEVEL IS NOT NULL
        """)
        education_total = cursor.fetchone()[0]

        # HISTORICAL UNEMPLOYMENT TREND
        cursor.execute("""
            SELECT TREND_YEAR, UNEMPLOYMENT_RATE
            FROM SM_LABOUR_TREND
            ORDER BY TREND_YEAR
        """)

        trend_rows = cursor.fetchall()

        trend_years = [
            int(row[0]) for row in trend_rows
        ]

        trend_rates = [
            float(row[1]) for row in trend_rows
        ]

        # FORECAST COMPARISON
        cursor.execute("""
            SELECT
                FORECAST_YEAR,
                METHOD_NAME,
                FORECAST_RATE,
                MAE
            FROM VW_SM_FORECAST
            WHERE FORECAST_YEAR = 2026
            ORDER BY METHOD_NAME
        """)

        forecast_rows = cursor.fetchall()

        forecast_data = []

        for row in forecast_rows:
            forecast_data.append({
                "year": int(row[0]),
                "method": str(row[1]),
                "rate": float(row[2]),
                "mae": float(row[3]) if row[3] is not None else None
            })

        # TOTAL SKILLS GAP ENTRIES
        cursor.execute("""
            SELECT COUNT(*)
            FROM SM_SKILLS_GAP
        """)
        skills_gap_total = cursor.fetchone()[0]

        # SKILLS GAP ANALYSIS
        cursor.execute("""
            SELECT
                SKILL_NAME,
                GAP_DESCRIPTION,
                GAP_STATUS,
                TRAINING_TITLE,
                PROVIDER,
                TRAINING_LEVEL
            FROM VW_SM_SKILLS_TRAINING
            ORDER BY SKILL_NAME
        """)

        skills_gap_rows = cursor.fetchall()

        skills_gap_data = []

        for row in skills_gap_rows:
            skills_gap_data.append({
                "skill": row[0] or "Unknown",
                "description": row[1] or "No description",
                "status": row[2] or "Unknown",
                "training": row[3] or "Not assigned",
                "provider": row[4] or "Not specified",
                "level": row[5] or "Not specified"
            })

        return render_template(
            "analyst_dashboard.html",
            total_records=total_records,
            employment_total=employment_total,
            education_total=education_total,
            employment_labels=employment_labels,
            employment_values=employment_values,
            education_labels=education_labels,
            education_values=education_values,
            trend_years=trend_years,
            trend_rates=trend_rates,
            forecast_data=forecast_data,
            skills_gap_data=skills_gap_data,
            skills_gap_total=skills_gap_total
        )

    except Exception:

        app.logger.exception("Analyst dashboard error")

        flash(
            "Unable to load the analyst dashboard.",
            "error"
        )

        return redirect(url_for("home"))

    finally:

        if cursor:
            cursor.close()

        if connection:
            connection.close()
            
# =====================================================
# ADMIN DASHBOARD
# =====================================================

@app.route("/admin/dashboard")
@login_required
@role_required("ADMIN")
def admin_dashboard():

    connection = None
    cursor = None

    try:
        connection = get_connection()
        cursor = connection.cursor()

        # TOTAL REGISTERED USERS
        cursor.execute("""
            SELECT COUNT(*)
            FROM SM_USERS
        """)
        total_users = cursor.fetchone()[0]

        # JOBSEEKERS
        cursor.execute("""
            SELECT COUNT(*)
            FROM SM_USERS U
            JOIN SM_ROLES R ON U.ROLE_ID = R.ROLE_ID
            WHERE R.ROLE_NAME = 'JOBSEEKER'
        """)
        total_jobseekers = cursor.fetchone()[0]

        # EMPLOYERS
        cursor.execute("""
            SELECT COUNT(*)
            FROM SM_USERS U
            JOIN SM_ROLES R ON U.ROLE_ID = R.ROLE_ID
            WHERE R.ROLE_NAME = 'EMPLOYER'
        """)
        total_employers = cursor.fetchone()[0]

        # TOTAL JOBS
        cursor.execute("""
            SELECT COUNT(*)
            FROM SM_JOBS
        """)
        total_jobs = cursor.fetchone()[0]

        # TOTAL APPLICATIONS
        cursor.execute("""
            SELECT COUNT(*)
            FROM SM_APPLICATIONS
        """)
        total_applications = cursor.fetchone()[0]

        # RECENT REGISTERED USERS
        cursor.execute("""
            SELECT U.USER_ID, U.FULL_NAME, U.EMAIL,
                   R.ROLE_NAME, U.ACCOUNT_STATUS
            FROM SM_USERS U
            JOIN SM_ROLES R ON U.ROLE_ID = R.ROLE_ID
            ORDER BY U.USER_ID DESC
            FETCH FIRST 10 ROWS ONLY
        """)

        users = rows_as_dicts(cursor)

        return render_template(
            "admin_dashboard.html",
            total_users=total_users,
            total_jobseekers=total_jobseekers,
            total_employers=total_employers,
            total_jobs=total_jobs,
            total_applications=total_applications,
            users=users
        )

    except Exception:
        app.logger.exception("Admin dashboard error")
        flash("Could not load the Admin dashboard.", "error")
        return redirect(url_for("home"))

    finally:
        if cursor:
            cursor.close()
        if connection:
            connection.close()



# =====================================================
# OLLAMA AI ASSISTANT
# =====================================================

def ask_ollama(question):

    prompt = f"""
You are SkillMatch Assistant for SkillMatch Rwanda.

Respond naturally and politely to greetings and general conversation.

You can explain that SkillMatch Rwanda provides:
- Skills-based job matching
- Job application management
- Skills gap identification
- Training recommendations
- Rwanda labour market analysis
- Employment forecasting

Do not invent job listings, user profile information,
statistics or database results.

User message: {question}

Give a short, friendly response.
"""

    payload = {
        "model": "qwen2.5:0.5b",
        "prompt": prompt,
        "stream": False,
        "keep_alive": 0,
        "options": {
            "temperature": 0.3,
            "num_predict": 100
        }
    }

    data = json.dumps(payload).encode("utf-8")

    req = urllib.request.Request(
        "http://127.0.0.1:11434/api/generate",
        data=data,
        headers={"Content-Type": "application/json"}
    )

    with urllib.request.urlopen(req, timeout=60) as response:
        result = json.loads(response.read().decode("utf-8"))

    return result.get("response", "").strip()


# LOGOUT
@app.route("/logout")
def logout():
    session.clear()
    flash("You have signed out successfully.", "success")
    return redirect(url_for("login"))




@app.route("/ask-skillmatch", methods=["POST"])
def ask_skillmatch():

    connection = None
    cursor = None

    try:
        data = request.get_json(silent=True) or {}
        question = (data.get("question") or "").strip()

        if not question:
            return jsonify({"answer": "Please enter a question."}), 400

        if len(question) > 1000:
            return jsonify({
                "answer": "Please keep your question under 1000 characters."
            }), 400

        # Handle greetings using Ollama
        greetings = [
            "hi", "hello", "hey",
            "good morning", "good afternoon",
            "good evening", "how are you",
            "how are you doing", "thanks", "thank you"
        ]

        if question.lower().strip(" !?.") in greetings:
            try:
                answer = ask_ollama(question)

                if answer:
                    return jsonify({"answer": answer})

            except Exception:
                app.logger.exception("Ollama greeting error")

                return jsonify({
                    "answer": "Hello! Welcome to SkillMatch Rwanda. "
                              "How can I help you with jobs, skills or training?"
                })

        # Existing Oracle question-answering system
        connection = get_connection()
        cursor = connection.cursor()

        answer_var = cursor.var(oracledb.DB_TYPE_CLOB)

        cursor.callproc(
            "SM_ASK_PKG.ASK",
            [question, answer_var]
        )

        answer = answer_var.getvalue()

        if hasattr(answer, "read"):
            answer = answer.read()

        return jsonify({
            "answer": str(answer or "I could not find an answer.")
        })

    except Exception:
        app.logger.exception("Ask SkillMatch error")

        return jsonify({
            "answer": "Sorry, the assistant is temporarily unavailable. Please try again."
        }), 500

    finally:
        if cursor:
            cursor.close()

        if connection:
            connection.close()



if __name__ == "__main__":
    app.run(debug=True)
