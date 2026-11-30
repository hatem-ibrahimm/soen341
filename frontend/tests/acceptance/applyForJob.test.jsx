// Acceptance tests: Job Application Submission
// "Allow job seekers to apply for a job posting and provide confirmation
//  of successful application submission."
import { screen, within } from '@testing-library/react'
import { renderApp } from '../renderApp.jsx'

describe('Applying for a job', () => {
    test('recruiters do not see applicant navigation or job application actions', async () => {
        const { user } = renderApp('/jobs', { role: 'recruiter' })

        expect(await screen.findByText('15 job(s) found.')).toBeInTheDocument()
        expect(screen.queryByRole('link', { name: 'My Applications' })).not.toBeInTheDocument()
        expect(screen.queryByRole('link', { name: 'Job Dashboard' })).not.toBeInTheDocument()
        expect(screen.queryByRole('link', { name: 'Apply' })).not.toBeInTheDocument()

        await user.click(screen.getByRole('button', { name: 'Open profile menu' }))
        expect(screen.queryByRole('menuitem', { name: 'My Applications' })).not.toBeInTheDocument()
        expect(screen.queryByRole('menuitem', { name: 'Job Dashboard' })).not.toBeInTheDocument()
    })

    test.each(['/applications', '/dashboard', '/jobs/job-101/apply'])(
        'recruiters are redirected from %s',
        async (path) => {
            renderApp(path, { role: 'recruiter' })

            expect(await screen.findByRole('heading', { name: 'Recruiter Workspace' })).toBeInTheDocument()
        },
    )

    test('the application form is pre-filled from the profile', async () => {
        renderApp('/jobs/job-101/apply', { role: 'job_seeker' })

        expect(await screen.findByRole('heading', { name: 'Apply to Northwind Labs' })).toBeInTheDocument()
        expect(screen.getByLabelText(/Email/)).toHaveValue('maya.tremblay@gmail.com')
        expect(screen.getByLabelText(/Phone/)).toHaveValue('514-555-0182')
    })

    test('a phone number is required', async () => {
        const { user } = renderApp('/jobs/job-101/apply', { role: 'job_seeker' })
        await screen.findByRole('heading', { name: 'Apply to Northwind Labs' })

        await user.clear(screen.getByLabelText(/Phone/))
        await user.click(screen.getByRole('button', { name: 'Submit application' }))

        expect(await screen.findByText('Phone number is required.')).toBeInTheDocument()
        expect(screen.getByRole('heading', { name: 'Apply to Northwind Labs' })).toBeInTheDocument()
    })

    test('submitting shows a confirmation and the job is then tracked', async () => {
        const { user } = renderApp('/jobs/job-101/apply', { role: 'job_seeker' })
        await screen.findByRole('heading', { name: 'Apply to Northwind Labs' })

        await user.type(screen.getByLabelText(/Why are you a good fit/), 'I build accessible React apps.')
        await user.click(screen.getByRole('button', { name: 'Submit application' }))

        // Confirmation page
        expect(await screen.findByRole('heading', { name: 'Application submitted!' })).toBeInTheDocument()

        // It now appears in "My Applications": 13 sample applications + this one,
        // and one more in the "Applied" status
        await user.click(screen.getAllByRole('link', { name: 'My Applications' }).find((link) => link.getAttribute('href')?.startsWith('/applications?highlight=')))
        expect(await screen.findByRole('heading', { level: 3, name: 'Junior Frontend Developer' })).toBeInTheDocument()
        expect(screen.getByRole('tab', { name: /14\s*All/ })).toBeInTheDocument()
        expect(screen.getByRole('tab', { name: /5\s*Applied/ })).toBeInTheDocument()
    })

    test('a job already applied to shows "My Applications" instead of "Apply"', async () => {
        renderApp('/jobs', { role: 'job_seeker' })
        const card = (await screen.findByRole('heading', { level: 2, name: 'React Developer' })).closest('li')

        expect(within(card).getByRole('link', { name: 'My Applications' })).toBeInTheDocument()
        expect(within(card).queryByRole('link', { name: 'Apply' })).not.toBeInTheDocument()
    })
})
