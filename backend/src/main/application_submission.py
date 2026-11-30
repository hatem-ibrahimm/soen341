
import uuid

from flask import jsonify, request
from src.main.email_service import send_email


MAX_COVER_LETTER_LENGTH = 2000


def _valid_uuid(value):
    if not isinstance(value, str):
        return False
    try:
        uuid.UUID(value)
        return True
    except (ValueError, AttributeError):
        return False


def _parse_job_id(value):
    """Return a positive PostgreSQL job ID, or None for invalid inputs."""
    if isinstance(value, bool):
        return None
    if isinstance(value, int):
        job_id = value
    elif isinstance(value, str) and value.isascii() and value.isdecimal():
        job_id = int(value)
    else:
        return None
    return job_id if 0 < job_id <= (2**63 - 1) else None


def _format_application(row):
    """Map the SQL result columns to an API-friendly response."""
    submitted_at = row[5]
    return {
        "id": str(row[0]),
        "applicant_id": str(row[1]),
        "job_id": row[2],
        "resume_id": str(row[3]) if row[3] is not None else None,
        "status": row[4],
        "submitted_at": (
            submitted_at.isoformat()
            if hasattr(submitted_at, "isoformat")
            else str(submitted_at)
        ),
    }


def register_application_submission_routes(
    app, get_connection, get_current_user, get_account_role
):
    """Install submission route using the current app's auth and DB helpers."""

    @app.post("/api/applications")
    def submit_job_application():
        user = get_current_user()
        if user is None:
            return jsonify({"error": "Authentication required."}), 401

        payload = request.get_json(silent=True)
        if not isinstance(payload, dict):
            return jsonify({"error": "Request body must be a JSON object."}), 400

        job_id = _parse_job_id(payload.get("job_id"))
        resume_id = payload.get("resume_id")
        cover_letter = payload.get("cover_letter", "")

        if job_id is None:
            return jsonify({"error": "job_id must be a positive integer."}), 400
        if resume_id is not None and not _valid_uuid(resume_id):
            return jsonify({"error": "resume_id must be a valid UUID."}), 400
        if not isinstance(cover_letter, str):
            return jsonify({"error": "cover_letter must be text."}), 400
        cover_letter = cover_letter.strip()
        if len(cover_letter) > MAX_COVER_LETTER_LENGTH:
            return jsonify({
                "error": "cover_letter must be 2000 characters or fewer."
            }), 400

        try:
            if get_account_role(user) == "recruiter":
                return jsonify({"error": "Recruiters cannot apply to jobs."}), 403
        except Exception:
            app.logger.exception(
                "Account role lookup failed during application submission"
            )
            return jsonify({"error": "Unable to determine account role."}), 503

        applicant_id = str(user.id)
        if not _valid_uuid(applicant_id):
            app.logger.error("Authenticated Supabase user ID is not a UUID")
            return jsonify({"error": "Unable to submit application."}), 500

        conn = None
        cursor = None
        try:
            conn = get_connection()
            cursor = conn.cursor()

            # Check that the job is published and retrieve its recruiter.
            cursor.execute(
                """
                SELECT id, recruiter_id
                FROM public.jobs
                WHERE id = %s AND status = %s
                """,
                (job_id, "published"),
            )

            job_row = cursor.fetchone()

            if job_row is None:
                return jsonify({
                    "error": "Job not found or not open for applications."
                }), 404

            recruiter_id = job_row[1]

            # Validate that the optional resume belongs to the applicant.
            if resume_id is not None:
                cursor.execute(
                    """
                    SELECT id
                    FROM resumes
                    WHERE id = %s AND profile_id = %s
                    """,
                    (resume_id, applicant_id),
                )
                if cursor.fetchone() is None:
                    return jsonify({
                        "error": "Resume not found for this account."
                    }), 404

            # Insert the application.
            cursor.execute(
                """
                INSERT INTO applications (
                    applicant_id,
                    job_id,
                    resume_id,
                    cover_letter,
                    status
                )
                VALUES (%s, %s, %s, %s, %s)
                RETURNING id, applicant_id, job_id,
                          resume_id, status, created_at
                """,
                (
                    applicant_id,
                    job_id,
                    resume_id,
                    cover_letter or None,
                    "Applied",
                ),
            )
            row = cursor.fetchone()

            # Create the recruiter's in-app notification.
            cursor.execute(
                """
                INSERT INTO notifications (
                    user_id,
                    application_id,
                    type,
                    title,
                    message
                )
                VALUES (%s, %s, %s, %s, %s)
                """,
                (
                    str(recruiter_id),
                    str(row[0]),
                    "new_application",
                    "New Job Application",
                    "A candidate has submitted an application for your job posting.",
                ),
            )

            # Commit the application and notification together.
            conn.commit()

            response_data = {
                "message": "Application submitted successfully.",
                "application": _format_application(row),
            }

        except Exception as exc:
            if conn is not None:
                conn.rollback()
            if getattr(exc, "pgcode", None) == "23505":
                return jsonify({
                    "error": "You have already applied to this job."
                }), 409
            app.logger.exception("Job application submission failed")
            return jsonify({
                "error": "Unable to submit application at this time."
            }), 500
        finally:
            if cursor is not None:
                cursor.close()
            if conn is not None:
                conn.close()
        # EMAIL FEATURE
        # Email failures must not affect successful application submissions.
        email_conn = None
        email_cursor = None

        try:
            email_conn = get_connection()
            email_cursor = email_conn.cursor()

            # Look up the recruiter's email address.
            email_cursor.execute(
                """
                SELECT email
                FROM profiles
                WHERE id = %s
                """,
                (str(recruiter_id),),
            )

            email_row = email_cursor.fetchone()

            if email_row and isinstance(email_row[0], str) and email_row[0]:
                send_email(
                    email_row[0],
                    "CareerConnect - New Job Application",
                    "A candidate has submitted an application for your job posting.",
                )

        except Exception:
            app.logger.warning(
                "Optional new application email could not be sent.",
                exc_info=True,
            )

        finally:
            if email_cursor is not None:
                email_cursor.close()
            if email_conn is not None:
                email_conn.close()

        return jsonify(response_data), 201
