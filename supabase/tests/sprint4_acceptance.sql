-- Sprint 4 acceptance tests - database level
--
-- How to run: paste the whole file into the Supabase SQL Editor and run it
-- (or use psql -f). The result is a table with one row per test, and every
-- row should say PASS. The file stops with an error if any test fails, so
-- CI can run it too.
--
-- Covers:
--   * the structure of the whole database (tables, columns, row level
--     security, triggers, functions, storage buckets, applied migrations)
--   * Sprint 4 features: contact details on applications, AI resume
--     feedback, interview time options and interview messages
--   * the bugs fixed this sprint, so they cannot come back
--
-- All test data is created inside a block that is rolled back at the end,
-- so nothing is saved to the database.
--
-- When a new migration is added, add its version to the DB-MIGRATIONS list.

DO $t$
DECLARE
  results jsonb := '[]'::jsonb;
  recruiter uuid := 'f4000000-0000-4000-8000-000000000001';
  rival     uuid := 'f4000000-0000-4000-8000-000000000002';
  seeker    uuid := 'f4000000-0000-4000-8000-000000000003';
  outsider  uuid := 'f4000000-0000-4000-8000-000000000004';
  v_job bigint;
  v_app uuid;
  v_other_app uuid;
  v_resume uuid;
  v_other_resume uuid;
  v_interview uuid;
  v_opt1 uuid;
  v_opt2 uuid;
  v_opt3 uuid;
  missing text;
  n int;
  ok boolean;
BEGIN
  -- =======================================================================
  -- Structure
  -- =======================================================================
  WITH expected(table_name, column_name) AS (
    VALUES
      ('profiles','id'),('profiles','first_name'),('profiles','last_name'),('profiles','title'),
      ('profiles','email'),('profiles','phone_number'),('profiles','location'),('profiles','bio'),
      ('profiles','profile_picture_path'),('profiles','created_at'),('profiles','updated_at'),
      ('work_experiences','profile_id'),('education','profile_id'),('skills','profile_id'),('skills','name'),
      ('resumes','id'),('resumes','profile_id'),('resumes','file_name'),('resumes','storage_path'),
      ('resumes','content_type'),('resumes','file_size'),('resumes','uploaded_at'),
      ('jobs','id'),('jobs','recruiter_id'),('jobs','title'),('jobs','company_name'),('jobs','location'),
      ('jobs','category'),('jobs','description'),('jobs','required_skills'),('jobs','min_salary'),
      ('jobs','max_salary'),('jobs','status'),('jobs','application_deadline'),('jobs','created_at'),
      ('applications','id'),('applications','applicant_id'),('applications','job_id'),
      ('applications','resume_id'),('applications','cover_letter'),('applications','status'),
      ('applications','created_at'),('applications','contact_email'),('applications','contact_phone'),
      ('notifications','id'),('notifications','user_id'),('notifications','application_id'),
      ('notifications','type'),('notifications','title'),('notifications','message'),
      ('notifications','is_read'),('notifications','created_at'),
      ('application_status_history','application_id'),('application_status_history','old_status'),
      ('application_status_history','new_status'),('application_status_history','changed_at'),
      ('recruiters','id'),('recruiters','full_name'),('recruiters','company_name'),
      ('recruiters','company_website'),('recruiters','company_description'),('recruiters','role_title'),
      ('interviews','id'),('interviews','application_id'),('interviews','scheduled_at'),
      ('interviews','location'),('interviews','notes'),('interviews','status'),
      ('interviews','reminder_sent_at'),
      ('resume_feedback','resume_id'),('resume_feedback','resume_updated_at'),
      ('resume_feedback','strengths'),('resume_feedback','areas_for_improvement'),
      ('resume_feedback','recommendations'),('resume_feedback','generated_at'),
      ('interview_options','id'),('interview_options','application_id'),
      ('interview_options','proposed_at'),('interview_options','proposed_by'),
      ('interview_options','is_final'),('interview_options','created_at'),
      ('interview_messages','id'),('interview_messages','application_id'),
      ('interview_messages','sender_id'),('interview_messages','message'),
      ('interview_messages','created_at')
  )
  SELECT string_agg(e.table_name || '.' || e.column_name, ', ')
  INTO missing
  FROM expected AS e
  LEFT JOIN information_schema.columns AS c
    ON c.table_schema = 'public' AND c.table_name = e.table_name AND c.column_name = e.column_name
  WHERE c.column_name IS NULL;
  results := results || jsonb_build_object('feature', 'Structure', 'test', 'DB-TABLES',
    'checks', 'every table and column the app uses exists',
    'result', COALESCE('FAIL: missing ' || missing, 'PASS'));

  SELECT string_agg(c.relname, ', ') INTO missing
  FROM pg_class AS c JOIN pg_namespace AS ns ON ns.oid = c.relnamespace
  WHERE ns.nspname = 'public' AND c.relkind = 'r' AND NOT c.relrowsecurity;
  results := results || jsonb_build_object('feature', 'Structure', 'test', 'DB-RLS',
    'checks', 'row level security is on for every table',
    'result', COALESCE('FAIL: off for ' || missing, 'PASS'));

  SELECT string_agg(t, ', ') INTO missing
  FROM unnest(ARRAY['on_auth_user_created', 'on_auth_recruiter_created', 'log_application_status',
                    'set_profiles_updated_at', 'set_work_experiences_updated_at',
                    'set_education_updated_at', 'set_jobs_updated_at', 'set_applications_updated_at',
                    'set_recruiters_updated_at', 'set_interviews_updated_at']) AS t
  WHERE NOT EXISTS (SELECT 1 FROM pg_trigger WHERE tgname = t AND NOT tgisinternal);
  results := results || jsonb_build_object('feature', 'Structure', 'test', 'DB-TRIGGERS',
    'checks', 'sign-up, status history and updated-at triggers exist',
    'result', COALESCE('FAIL: missing ' || missing, 'PASS'));

  SELECT string_agg(p.proname, ', ') INTO missing
  FROM pg_proc AS p JOIN pg_namespace AS ns ON ns.oid = p.pronamespace
  WHERE ns.nspname = 'public' AND p.prosecdef
    AND NOT EXISTS (SELECT 1 FROM unnest(p.proconfig) AS cfg WHERE cfg LIKE 'search_path=%');
  results := results || jsonb_build_object('feature', 'Structure', 'test', 'DB-FUNCTIONS',
    'checks', 'every security definer function has a fixed search_path',
    'result', COALESCE('FAIL: ' || missing, 'PASS'));

  SELECT string_agg(f, ', ') INTO missing
  FROM unnest(ARRAY['public.owns_resume(uuid)', 'public.application_resume_is_owned(uuid)',
                    'public.can_access_interview(uuid)']) AS f
  WHERE to_regprocedure(f) IS NULL
     OR has_function_privilege('anon', to_regprocedure(f), 'EXECUTE');
  results := results || jsonb_build_object('feature', 'Structure', 'test', 'DB-HELPERS',
    'checks', 'the access-check helper functions exist and anonymous users cannot call them',
    'result', COALESCE('FAIL: ' || missing, 'PASS'));

  results := results || jsonb_build_object('feature', 'Structure', 'test', 'DB-STORAGE',
    'checks', 'the resumes and profile-pictures buckets exist and are private',
    'result', CASE WHEN to_regclass('storage.buckets') IS NULL THEN 'FAIL: storage schema missing'
                   WHEN (SELECT count(*) FROM storage.buckets
                         WHERE id IN ('resumes', 'profile-pictures') AND NOT public) = 2
                   THEN 'PASS' ELSE 'FAIL' END);

  IF to_regclass('supabase_migrations.schema_migrations') IS NULL THEN
    missing := 'SKIP: not a Supabase database';
  ELSE
    EXECUTE 'SELECT string_agg(v, '', '') FROM unnest($1) AS v
             WHERE v NOT IN (SELECT version FROM supabase_migrations.schema_migrations)'
      INTO missing
      USING ARRAY['20260927040229','20260927205357','20260928050806','20261025203413','20261025210000',
                  '20261026120000','20261026120100','20261026120200','20261114063723','20261114082419',
                  '20261115085104','20261115090114','20261115092531','20261115100408','20261115104938',
                  '20261116133000','20261116140200','20261123171000','20261125200613','20261127170000',
                  '20261127180000','20261127190000','20261129230000'];
    missing := COALESCE('FAIL: missing ' || missing, 'PASS');
  END IF;
  results := results || jsonb_build_object('feature', 'Structure', 'test', 'DB-MIGRATIONS',
    'checks', 'every migration in the repository is applied', 'result', missing);

  BEGIN
    -- =====================================================================
    -- Setup: two recruiters, two job seekers, one posting, two applications
    -- =====================================================================
    INSERT INTO auth.users (id, email, raw_user_meta_data, raw_app_meta_data) VALUES
      (recruiter, 's4-recruiter@test.invalid',
       '{"first_name": "Rae", "last_name": "Recruiter", "role": "recruiter", "company_name": "Northwind"}', '{}'),
      (rival, 's4-rival@test.invalid',
       '{"first_name": "Rob", "last_name": "Rival", "role": "recruiter", "company_name": "Contoso"}', '{}'),
      (seeker, 's4-seeker@test.invalid',
       '{"first_name": "Ada", "last_name": "Seeker", "role": "job_seeker"}', '{}'),
      (outsider, 's4-outsider@test.invalid',
       '{"first_name": "Bob", "last_name": "Other", "role": "job_seeker"}', '{}');

    UPDATE public.profiles SET phone_number = '514-555-0100' WHERE id = seeker;

    INSERT INTO public.jobs (recruiter_id, title, company_name, location, category, description, status)
    VALUES (recruiter, 'Junior Developer', 'Northwind', 'Montreal, QC', 'Engineering', 'Build things.', 'published')
    RETURNING id INTO v_job;

    INSERT INTO public.resumes (profile_id, file_name, storage_path, content_type, file_size)
    VALUES (seeker, 'cv.pdf', seeker::text || '/cv.pdf', 'application/pdf', 1000)
    RETURNING id INTO v_resume;
    INSERT INTO public.resumes (profile_id, file_name, storage_path, content_type, file_size)
    VALUES (outsider, 'cv.pdf', outsider::text || '/cv.pdf', 'application/pdf', 1000)
    RETURNING id INTO v_other_resume;

    INSERT INTO public.applications (applicant_id, job_id, resume_id, status)
    VALUES (outsider, v_job, v_other_resume, 'Applied')
    RETURNING id INTO v_other_app;

    -- =====================================================================
    -- Fixed this sprint: signing up and applying
    -- =====================================================================
    BEGIN
      results := results || jsonb_build_object('feature', 'Bug fixes', 'test', 'AT-S4-B1',
        'checks', 'signing up as a recruiter works and creates one profile and one recruiter record',
        'result', CASE WHEN (SELECT count(*) FROM public.profiles WHERE id = recruiter) = 1
                        AND (SELECT count(*) FROM public.recruiters WHERE id = recruiter) = 1
                        AND NOT EXISTS (SELECT 1 FROM public.recruiters WHERE id IN (seeker, outsider))
                       THEN 'PASS' ELSE 'FAIL' END);

      PERFORM set_config('request.jwt.claim.sub', seeker::text, true);
      PERFORM set_config('request.jwt.claims', json_build_object('sub', seeker, 'role', 'authenticated')::text, true);
      SET LOCAL ROLE authenticated;

      -- this used to fail with "infinite recursion detected in policy"
      INSERT INTO public.applications (applicant_id, job_id, resume_id, cover_letter,
                                       contact_email, contact_phone, status)
      VALUES (seeker, v_job, v_resume, 'Hello', 'ada@example.com', '514-555-0100', 'Applied')
      RETURNING id INTO v_app;
      results := results || jsonb_build_object('feature', 'Bug fixes', 'test', 'AT-S4-B2',
        'checks', 'a job seeker can apply with their own resume',
        'result', CASE WHEN v_app IS NOT NULL THEN 'PASS' ELSE 'FAIL' END);

      PERFORM set_config('request.jwt.claim.sub', outsider::text, true);
      PERFORM set_config('request.jwt.claims', json_build_object('sub', outsider, 'role', 'authenticated')::text, true);
      DELETE FROM public.applications WHERE id = v_other_app;
      ok := false;
      BEGIN
        INSERT INTO public.applications (applicant_id, job_id, resume_id, status)
        VALUES (outsider, v_job, v_resume, 'Applied');
      EXCEPTION WHEN insufficient_privilege THEN ok := true;
      END;
      RESET ROLE;
      -- put the other application back for the tests below
      INSERT INTO public.applications (id, applicant_id, job_id, resume_id, status)
      VALUES (v_other_app, outsider, v_job, v_other_resume, 'Applied');
      results := results || jsonb_build_object('feature', 'Bug fixes', 'test', 'AT-S4-B3',
        'checks', 'a job seeker cannot apply with someone else''s resume',
        'result', CASE WHEN ok THEN 'PASS' ELSE 'FAIL' END);
    EXCEPTION WHEN OTHERS THEN
      RESET ROLE;
      results := results || jsonb_build_object('feature', 'Bug fixes', 'test', 'AT-S4-B',
        'checks', 'could not run', 'result', 'ERROR: ' || SQLERRM);
    END;

    -- =====================================================================
    -- Contact details saved with each application
    -- =====================================================================
    BEGIN
      results := results || jsonb_build_object('feature', 'Contact details', 'test', 'AT-S4-C1',
        'checks', 'an application keeps the email and phone number given when applying',
        'result', CASE WHEN (SELECT contact_email FROM public.applications WHERE id = v_app) = 'ada@example.com'
                        AND (SELECT contact_phone FROM public.applications WHERE id = v_app) = '514-555-0100'
                       THEN 'PASS' ELSE 'FAIL' END);

      PERFORM set_config('request.jwt.claim.sub', seeker::text, true);
      PERFORM set_config('request.jwt.claims', json_build_object('sub', seeker, 'role', 'authenticated')::text, true);
      SET LOCAL ROLE authenticated;
      UPDATE public.profiles SET phone_number = '438-555-0199' WHERE id = seeker;
      RESET ROLE;
      results := results || jsonb_build_object('feature', 'Contact details', 'test', 'AT-S4-C2',
        'checks', 'changing the profile later does not change past applications',
        'result', CASE WHEN (SELECT phone_number FROM public.profiles WHERE id = seeker) = '438-555-0199'
                        AND (SELECT contact_phone FROM public.applications WHERE id = v_app) = '514-555-0100'
                       THEN 'PASS' ELSE 'FAIL' END);
    EXCEPTION WHEN OTHERS THEN
      RESET ROLE;
      results := results || jsonb_build_object('feature', 'Contact details', 'test', 'AT-S4-C',
        'checks', 'could not run', 'result', 'ERROR: ' || SQLERRM);
    END;

    -- =====================================================================
    -- AI resume feedback (saved by the backend only)
    -- =====================================================================
    BEGIN
      INSERT INTO public.resume_feedback (resume_id, resume_updated_at, strengths,
                                          areas_for_improvement, recommendations)
      VALUES (v_resume, (SELECT uploaded_at FROM public.resumes WHERE id = v_resume),
              '["Clear layout"]', '["Add metrics"]', '["Quantify results"]');
      -- generating again replaces the old feedback, the same way the backend does it
      INSERT INTO public.resume_feedback (resume_id, resume_updated_at, strengths,
                                          areas_for_improvement, recommendations)
      VALUES (v_resume, (SELECT uploaded_at FROM public.resumes WHERE id = v_resume),
              '["Strong projects"]', '[]', '["Add a summary"]')
      ON CONFLICT (resume_id) DO UPDATE SET
        strengths = EXCLUDED.strengths,
        areas_for_improvement = EXCLUDED.areas_for_improvement,
        recommendations = EXCLUDED.recommendations,
        generated_at = now();
      results := results || jsonb_build_object('feature', 'AI resume feedback', 'test', 'AT-S4-F1',
        'checks', 'feedback is saved for a resume and replaced, not duplicated, when generated again',
        'result', CASE WHEN (SELECT count(*) FROM public.resume_feedback WHERE resume_id = v_resume) = 1
                        AND (SELECT strengths FROM public.resume_feedback WHERE resume_id = v_resume)
                            = '["Strong projects"]'::jsonb
                       THEN 'PASS' ELSE 'FAIL' END);

      ok := false;
      BEGIN
        UPDATE public.resume_feedback SET strengths = '{"text": "not a list"}' WHERE resume_id = v_resume;
      EXCEPTION WHEN check_violation THEN ok := true;
      END;
      results := results || jsonb_build_object('feature', 'AI resume feedback', 'test', 'AT-S4-F2',
        'checks', 'strengths, improvements and recommendations must be lists',
        'result', CASE WHEN ok THEN 'PASS' ELSE 'FAIL' END);

      PERFORM set_config('request.jwt.claim.sub', seeker::text, true);
      PERFORM set_config('request.jwt.claims', json_build_object('sub', seeker, 'role', 'authenticated')::text, true);
      SET LOCAL ROLE authenticated;
      ok := false;
      BEGIN
        PERFORM 1 FROM public.resume_feedback;
      EXCEPTION WHEN insufficient_privilege THEN ok := true;
      END;
      IF ok THEN
        ok := false;
        BEGIN
          DELETE FROM public.resume_feedback WHERE resume_id = v_resume;
        EXCEPTION WHEN insufficient_privilege THEN ok := true;
        END;
      END IF;
      RESET ROLE;
      results := results || jsonb_build_object('feature', 'AI resume feedback', 'test', 'AT-S4-F3',
        'checks', 'users cannot read or change feedback directly, only through the backend',
        'result', CASE WHEN ok THEN 'PASS' ELSE 'FAIL' END);
    EXCEPTION WHEN OTHERS THEN
      RESET ROLE;
      results := results || jsonb_build_object('feature', 'AI resume feedback', 'test', 'AT-S4-F',
        'checks', 'could not run', 'result', 'ERROR: ' || SQLERRM);
    END;

    -- =====================================================================
    -- Interview time options: the recruiter proposes, the job seeker picks
    -- =====================================================================
    BEGIN
      PERFORM set_config('request.jwt.claim.sub', recruiter::text, true);
      PERFORM set_config('request.jwt.claims', json_build_object('sub', recruiter, 'role', 'authenticated')::text, true);
      SET LOCAL ROLE authenticated;

      UPDATE public.applications SET status = 'Interview' WHERE id = v_app;
      INSERT INTO public.interview_options (application_id, proposed_at, proposed_by)
      VALUES (v_app, now() + interval '3 days', recruiter) RETURNING id INTO v_opt1;
      INSERT INTO public.interview_options (application_id, proposed_at, proposed_by)
      VALUES (v_app, now() + interval '4 days', recruiter) RETURNING id INTO v_opt2;
      INSERT INTO public.interview_options (application_id, proposed_at, proposed_by)
      VALUES (v_app, now() + interval '5 days', recruiter) RETURNING id INTO v_opt3;

      PERFORM set_config('request.jwt.claim.sub', seeker::text, true);
      PERFORM set_config('request.jwt.claims', json_build_object('sub', seeker, 'role', 'authenticated')::text, true);
      SELECT count(*) INTO n FROM public.interview_options WHERE application_id = v_app;
      results := results || jsonb_build_object('feature', 'Interview times', 'test', 'AT-S4-I1',
        'checks', 'a recruiter can propose interview times and the candidate sees them',
        'result', CASE WHEN n = 3 THEN 'PASS' ELSE 'FAIL' END);

      PERFORM set_config('request.jwt.claim.sub', recruiter::text, true);
      PERFORM set_config('request.jwt.claims', json_build_object('sub', recruiter, 'role', 'authenticated')::text, true);
      ok := false;
      BEGIN
        INSERT INTO public.interview_options (application_id, proposed_at, proposed_by)
        VALUES (v_other_app, now() + interval '3 days', recruiter);
      EXCEPTION WHEN insufficient_privilege THEN ok := true;
      END;
      results := results || jsonb_build_object('feature', 'Interview times', 'test', 'AT-S4-I2',
        'checks', 'times can only be proposed once the candidate is at the Interview stage',
        'result', CASE WHEN ok THEN 'PASS' ELSE 'FAIL' END);

      PERFORM set_config('request.jwt.claim.sub', seeker::text, true);
      PERFORM set_config('request.jwt.claims', json_build_object('sub', seeker, 'role', 'authenticated')::text, true);
      ok := false;
      BEGIN
        INSERT INTO public.interview_options (application_id, proposed_at, proposed_by)
        VALUES (v_app, now() + interval '6 days', seeker);
      EXCEPTION WHEN insufficient_privilege THEN ok := true;
      END;
      results := results || jsonb_build_object('feature', 'Interview times', 'test', 'AT-S4-I3',
        'checks', 'a job seeker cannot propose times themselves',
        'result', CASE WHEN ok THEN 'PASS' ELSE 'FAIL' END);

      PERFORM set_config('request.jwt.claim.sub', rival::text, true);
      PERFORM set_config('request.jwt.claims', json_build_object('sub', rival, 'role', 'authenticated')::text, true);
      SELECT count(*) INTO n FROM public.interview_options WHERE application_id = v_app;
      ok := false;
      BEGIN
        INSERT INTO public.interview_options (application_id, proposed_at, proposed_by)
        VALUES (v_app, now() + interval '6 days', rival);
      EXCEPTION WHEN insufficient_privilege THEN ok := true;
      END;
      PERFORM set_config('request.jwt.claim.sub', outsider::text, true);
      PERFORM set_config('request.jwt.claims', json_build_object('sub', outsider, 'role', 'authenticated')::text, true);
      SELECT n + count(*) INTO n FROM public.interview_options WHERE application_id = v_app;
      results := results || jsonb_build_object('feature', 'Interview times', 'test', 'AT-S4-I4',
        'checks', 'another recruiter or job seeker cannot see or add times',
        'result', CASE WHEN ok AND n = 0 THEN 'PASS' ELSE 'FAIL' END);

      PERFORM set_config('request.jwt.claim.sub', recruiter::text, true);
      PERFORM set_config('request.jwt.claims', json_build_object('sub', recruiter, 'role', 'authenticated')::text, true);
      UPDATE public.interview_options SET is_final = true WHERE id = v_opt2;
      results := results || jsonb_build_object('feature', 'Interview times', 'test', 'AT-S4-I5',
        'checks', 'the recruiter cannot pick the time for the candidate',
        'result', CASE WHEN NOT (SELECT is_final FROM public.interview_options WHERE id = v_opt2)
                       THEN 'PASS' ELSE 'FAIL' END);

      PERFORM set_config('request.jwt.claim.sub', seeker::text, true);
      PERFORM set_config('request.jwt.claims', json_build_object('sub', seeker, 'role', 'authenticated')::text, true);
      ok := false;
      BEGIN
        UPDATE public.interview_options SET proposed_at = now() + interval '9 days' WHERE id = v_opt1;
      EXCEPTION WHEN insufficient_privilege THEN ok := true;
      END;
      results := results || jsonb_build_object('feature', 'Interview times', 'test', 'AT-S4-I6',
        'checks', 'the candidate cannot change a proposed time',
        'result', CASE WHEN ok THEN 'PASS' ELSE 'FAIL' END);

      UPDATE public.interview_options SET is_final = true WHERE id = v_opt1;
      results := results || jsonb_build_object('feature', 'Interview times', 'test', 'AT-S4-I7',
        'checks', 'the candidate can confirm one of the proposed times',
        'result', CASE WHEN (SELECT is_final FROM public.interview_options WHERE id = v_opt1)
                       THEN 'PASS' ELSE 'FAIL' END);

      ok := false;
      BEGIN
        UPDATE public.interview_options SET is_final = true WHERE id = v_opt3;
      EXCEPTION WHEN unique_violation THEN ok := true;
      END;
      results := results || jsonb_build_object('feature', 'Interview times', 'test', 'AT-S4-I8',
        'checks', 'only one time can be confirmed per application',
        'result', CASE WHEN ok THEN 'PASS' ELSE 'FAIL' END);

      PERFORM set_config('request.jwt.claim.sub', recruiter::text, true);
      PERFORM set_config('request.jwt.claims', json_build_object('sub', recruiter, 'role', 'authenticated')::text, true);
      DELETE FROM public.interview_options WHERE application_id = v_app;
      SELECT count(*) INTO n FROM public.interview_options WHERE application_id = v_app;
      results := results || jsonb_build_object('feature', 'Interview times', 'test', 'AT-S4-I9',
        'checks', 'the recruiter can withdraw unconfirmed times but not the confirmed one',
        'result', CASE WHEN n = 1 AND EXISTS (SELECT 1 FROM public.interview_options WHERE id = v_opt1)
                       THEN 'PASS' ELSE 'FAIL' END);
      RESET ROLE;
    EXCEPTION WHEN OTHERS THEN
      RESET ROLE;
      results := results || jsonb_build_object('feature', 'Interview times', 'test', 'AT-S4-I',
        'checks', 'could not run', 'result', 'ERROR: ' || SQLERRM);
    END;

    -- =====================================================================
    -- Interview messages between the recruiter and the candidate
    -- =====================================================================
    BEGIN
      PERFORM set_config('request.jwt.claim.sub', seeker::text, true);
      PERFORM set_config('request.jwt.claims', json_build_object('sub', seeker, 'role', 'authenticated')::text, true);
      SET LOCAL ROLE authenticated;
      INSERT INTO public.interview_messages (application_id, sender_id, message)
      VALUES (v_app, seeker, 'Could we do the morning?');

      PERFORM set_config('request.jwt.claim.sub', recruiter::text, true);
      PERFORM set_config('request.jwt.claims', json_build_object('sub', recruiter, 'role', 'authenticated')::text, true);
      INSERT INTO public.interview_messages (application_id, sender_id, message)
      VALUES (v_app, recruiter, 'Yes, 10am works.');
      SELECT count(*) INTO n FROM public.interview_messages WHERE application_id = v_app;

      PERFORM set_config('request.jwt.claim.sub', seeker::text, true);
      PERFORM set_config('request.jwt.claims', json_build_object('sub', seeker, 'role', 'authenticated')::text, true);
      results := results || jsonb_build_object('feature', 'Interview messages', 'test', 'AT-S4-M1',
        'checks', 'the recruiter and the candidate can message each other and both see the conversation',
        'result', CASE WHEN n = 2 AND (SELECT count(*) FROM public.interview_messages
                                       WHERE application_id = v_app) = 2
                       THEN 'PASS' ELSE 'FAIL' END);

      ok := false;
      BEGIN
        INSERT INTO public.interview_messages (application_id, sender_id, message)
        VALUES (v_app, recruiter, 'Pretending to be the recruiter');
      EXCEPTION WHEN insufficient_privilege THEN ok := true;
      END;
      results := results || jsonb_build_object('feature', 'Interview messages', 'test', 'AT-S4-M2',
        'checks', 'a user cannot send a message as someone else',
        'result', CASE WHEN ok THEN 'PASS' ELSE 'FAIL' END);

      ok := false;
      BEGIN
        UPDATE public.interview_messages SET message = 'edited' WHERE application_id = v_app;
      EXCEPTION WHEN insufficient_privilege THEN ok := true;
      END;
      IF ok THEN
        ok := false;
        BEGIN
          DELETE FROM public.interview_messages WHERE application_id = v_app;
        EXCEPTION WHEN insufficient_privilege THEN ok := true;
        END;
      END IF;
      results := results || jsonb_build_object('feature', 'Interview messages', 'test', 'AT-S4-M3',
        'checks', 'sent messages cannot be edited or deleted',
        'result', CASE WHEN ok THEN 'PASS' ELSE 'FAIL' END);

      PERFORM set_config('request.jwt.claim.sub', rival::text, true);
      PERFORM set_config('request.jwt.claims', json_build_object('sub', rival, 'role', 'authenticated')::text, true);
      SELECT count(*) INTO n FROM public.interview_messages WHERE application_id = v_app;
      ok := false;
      BEGIN
        INSERT INTO public.interview_messages (application_id, sender_id, message)
        VALUES (v_app, rival, 'Hello from another company');
      EXCEPTION WHEN insufficient_privilege THEN ok := true;
      END;
      PERFORM set_config('request.jwt.claim.sub', outsider::text, true);
      PERFORM set_config('request.jwt.claims', json_build_object('sub', outsider, 'role', 'authenticated')::text, true);
      SELECT n + count(*) INTO n FROM public.interview_messages WHERE application_id = v_app;
      results := results || jsonb_build_object('feature', 'Interview messages', 'test', 'AT-S4-M4',
        'checks', 'other users cannot read or join the conversation',
        'result', CASE WHEN ok AND n = 0 THEN 'PASS' ELSE 'FAIL' END);

      ok := false;
      BEGIN
        INSERT INTO public.interview_messages (application_id, sender_id, message)
        VALUES (v_other_app, outsider, 'Can we talk?');
      EXCEPTION WHEN insufficient_privilege THEN ok := true;
      END;
      results := results || jsonb_build_object('feature', 'Interview messages', 'test', 'AT-S4-M5',
        'checks', 'messaging only opens once the candidate is at the Interview stage',
        'result', CASE WHEN ok THEN 'PASS' ELSE 'FAIL' END);
      RESET ROLE;

      ok := false;
      BEGIN
        INSERT INTO public.interview_messages (application_id, sender_id, message) VALUES (v_app, seeker, '');
      EXCEPTION WHEN check_violation THEN ok := true;
      END;
      IF ok THEN
        ok := false;
        BEGIN
          INSERT INTO public.interview_messages (application_id, sender_id, message)
          VALUES (v_app, seeker, repeat('x', 2001));
        EXCEPTION WHEN check_violation THEN ok := true;
        END;
      END IF;
      results := results || jsonb_build_object('feature', 'Interview messages', 'test', 'AT-S4-M6',
        'checks', 'empty messages and messages over 2000 characters are rejected',
        'result', CASE WHEN ok THEN 'PASS' ELSE 'FAIL' END);
    EXCEPTION WHEN OTHERS THEN
      RESET ROLE;
      results := results || jsonb_build_object('feature', 'Interview messages', 'test', 'AT-S4-M',
        'checks', 'could not run', 'result', 'ERROR: ' || SQLERRM);
    END;

    -- =====================================================================
    -- Fixed this sprint: the candidate keeps their interview after the posting closes
    -- =====================================================================
    BEGIN
      PERFORM set_config('request.jwt.claim.sub', recruiter::text, true);
      PERFORM set_config('request.jwt.claims', json_build_object('sub', recruiter, 'role', 'authenticated')::text, true);
      SET LOCAL ROLE authenticated;
      INSERT INTO public.interviews (application_id, scheduled_at, location)
      VALUES (v_app, now() + interval '3 days', 'Room 101')
      RETURNING id INTO v_interview;
      UPDATE public.jobs SET status = 'archived' WHERE id = v_job;

      PERFORM set_config('request.jwt.claim.sub', seeker::text, true);
      PERFORM set_config('request.jwt.claims', json_build_object('sub', seeker, 'role', 'authenticated')::text, true);
      results := results || jsonb_build_object('feature', 'Bug fixes', 'test', 'AT-S4-B4',
        'checks', 'a candidate still sees their interview after the posting is archived',
        'result', CASE WHEN EXISTS (SELECT 1 FROM public.interviews WHERE id = v_interview)
                       THEN 'PASS' ELSE 'FAIL' END);
      RESET ROLE;
    EXCEPTION WHEN OTHERS THEN
      RESET ROLE;
      results := results || jsonb_build_object('feature', 'Bug fixes', 'test', 'AT-S4-B',
        'checks', 'could not run', 'result', 'ERROR: ' || SQLERRM);
    END;

    -- =====================================================================
    -- Deleting an account removes everything that belongs to it
    -- =====================================================================
    BEGIN
      DELETE FROM auth.users WHERE id = seeker;
      results := results || jsonb_build_object('feature', 'Accounts', 'test', 'AT-S4-CLEANUP',
        'checks', 'deleting an account removes its applications, feedback, interview times and messages',
        'result', CASE WHEN NOT EXISTS (SELECT 1 FROM public.applications WHERE id = v_app)
                        AND NOT EXISTS (SELECT 1 FROM public.resume_feedback WHERE resume_id = v_resume)
                        AND NOT EXISTS (SELECT 1 FROM public.interview_options WHERE application_id = v_app)
                        AND NOT EXISTS (SELECT 1 FROM public.interview_messages WHERE application_id = v_app)
                        AND NOT EXISTS (SELECT 1 FROM public.interviews WHERE id = v_interview)
                       THEN 'PASS' ELSE 'FAIL' END);
    EXCEPTION WHEN OTHERS THEN
      results := results || jsonb_build_object('feature', 'Accounts', 'test', 'AT-S4-CLEANUP',
        'checks', 'could not run', 'result', 'ERROR: ' || SQLERRM);
    END;

    -- undo everything above, keeping only the list of results
    RAISE EXCEPTION USING ERRCODE = 'AT001', MESSAGE = results::text;
  EXCEPTION
    WHEN SQLSTATE 'AT001' THEN
      results := SQLERRM::jsonb;
    WHEN OTHERS THEN
      results := results || jsonb_build_object('feature', 'Setup', 'test', 'SETUP',
        'checks', 'could not create the test data', 'result', 'ERROR: ' || SQLERRM);
  END;

  PERFORM set_config('at.sprint4_results', results::text, false);
END
$t$;

SELECT r ->> 'feature' AS feature,
       r ->> 'test'    AS test,
       r ->> 'checks'  AS checks,
       r ->> 'result'  AS result
FROM jsonb_array_elements(current_setting('at.sprint4_results')::jsonb) AS r;

DO $assert$
DECLARE failures text;
BEGIN
  SELECT string_agg(format('%s: %s (%s)', r ->> 'test', r ->> 'result', r ->> 'checks'), '; ')
  INTO failures
  FROM jsonb_array_elements(current_setting('at.sprint4_results')::jsonb) AS r
  WHERE r ->> 'result' NOT IN ('PASS') AND r ->> 'result' NOT LIKE 'SKIP%';

  IF failures IS NOT NULL THEN
    RAISE EXCEPTION 'Sprint 4 acceptance tests failed: %', failures;
  END IF;
END
$assert$;
