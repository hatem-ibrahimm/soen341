import { screen, waitFor } from '@testing-library/react'
import { renderApp } from '../renderApp.jsx'

const applicationId = '3f9c2a71-5b8e-4d20-9a61-0c7e4b2d8f13'
const localDateTimeInDays = (days) => {
    const date = new Date(Date.now() + days * 24 * 60 * 60 * 1000)
    date.setSeconds(0, 0)
    return new Date(date.getTime() - date.getTimezoneOffset() * 60 * 1000)
        .toISOString()
        .slice(0, 16)
}

describe('Interview coordination', () => {
    test('recruiter proposes three dates and the job seeker confirms one', async () => {
        const recruiter = renderApp(`/applications/${applicationId}/interview`, { role: 'recruiter' })

        expect(await screen.findByRole('heading', { name: 'Propose three interview times' })).toBeInTheDocument()
        expect(screen.getAllByLabelText(/^Date and time/)).toHaveLength(3)

        for (const [index, input] of screen.getAllByLabelText(/^Date and time/).entries()) {
            await recruiter.user.type(input, localDateTimeInDays(index + 1))
        }
        await recruiter.user.click(screen.getByRole('button', { name: 'Send three interview times' }))

        await waitFor(() => {
            expect(screen.getByText('Three times sent. Waiting for the job seeker to choose one.')).toBeInTheDocument()
        })
        expect(screen.getAllByText(/Awaiting job seeker selection/)).toHaveLength(3)
        recruiter.unmount()

        const jobSeeker = renderApp(`/applications/${applicationId}/interview`, { role: 'job_seeker' })
        expect(await screen.findAllByRole('button', { name: 'Choose this time' })).toHaveLength(3)
        await jobSeeker.user.click(screen.getAllByRole('button', { name: 'Choose this time' })[1])

        expect(await screen.findByText('Interview time confirmed by the job seeker')).toBeInTheDocument()
        expect(screen.getByText('Confirmed')).toBeInTheDocument()
        expect(screen.queryByRole('button', { name: 'Choose this time' })).not.toBeInTheDocument()
    })
})
