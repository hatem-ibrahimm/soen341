DROP POLICY IF EXISTS interview_options_applicant_insert
  ON public.interview_options;
CREATE POLICY interview_options_recruiter_insert
  ON public.interview_options FOR INSERT TO authenticated
  WITH CHECK (
    proposed_by = (SELECT auth.uid()) AND EXISTS (
      SELECT 1
      FROM public.applications a
      JOIN public.jobs j ON j.id = a.job_id
      WHERE a.id = application_id
        AND j.recruiter_id = (SELECT auth.uid())
        AND a.status = 'Interview'
    )
  );

DROP POLICY IF EXISTS interview_options_recruiter_update
  ON public.interview_options;
CREATE POLICY interview_options_applicant_update
  ON public.interview_options FOR UPDATE TO authenticated
  USING (EXISTS (
    SELECT 1
    FROM public.applications a
    WHERE a.id = application_id
      AND a.applicant_id = (SELECT auth.uid())
      AND a.status = 'Interview'
  ))
  WITH CHECK (EXISTS (
    SELECT 1
    FROM public.applications a
    WHERE a.id = application_id
      AND a.applicant_id = (SELECT auth.uid())
      AND a.status = 'Interview'
  ));

CREATE POLICY interview_options_recruiter_delete
  ON public.interview_options FOR DELETE TO authenticated
  USING (
    NOT is_final AND EXISTS (
      SELECT 1
      FROM public.applications a
      JOIN public.jobs j ON j.id = a.job_id
      WHERE a.id = application_id
        AND j.recruiter_id = (SELECT auth.uid())
        AND a.status = 'Interview'
    )
  );

GRANT DELETE ON TABLE public.interview_options TO authenticated;
