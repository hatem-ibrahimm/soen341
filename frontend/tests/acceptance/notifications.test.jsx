// Acceptance tests: Application status notifications (Sprint 3)
// Job seekers see updates about their applications and can mark them as read.
import { screen, waitFor } from '@testing-library/react'
import { readDb, writeDb } from '../../src/services/mockStore.js'
import { renderApp } from '../renderApp.jsx'

const navLink = () => screen.getByRole('link', { name: /^Notifications/ })

describe('Notifications', () => {
    test('status updates are listed, with the unread count in the top bar', async () => {
        renderApp('/notifications')

        expect(await screen.findByRole('heading', { level: 1, name: 'Notifications' })).toBeInTheDocument()
        expect((await screen.findAllByRole('heading', { name: 'Application Status Updated' })).length).toBeGreaterThan(0)
        await waitFor(() => expect(navLink()).toHaveTextContent('15'))
    })

    test('marking a notification as read lowers the unread count', async () => {
        const { user } = renderApp('/notifications')
        await waitFor(() => expect(navLink()).toHaveTextContent('15'))

        const [first] = await screen.findAllByRole('button', { name: 'Mark as read' })
        await user.click(first)

        await waitFor(() => expect(navLink()).toHaveTextContent('14'))
    })

    test('deleting a notification removes it from the list', async () => {
        const { user } = renderApp('/notifications')
        await waitFor(() => expect(navLink()).toHaveTextContent('14'))

        const statusUpdates = await screen.findAllByRole('heading', {
            name: 'Application Status Updated',
        })
        const beforeCount = statusUpdates.length
        await user.click(screen.getAllByRole('button', { name: /^Delete notification:/ })[0])

        await waitFor(() => {
            expect(screen.queryAllByRole('heading', {
                name: 'Application Status Updated',
            })).toHaveLength(beforeCount - 1)
        })
        await waitFor(() => expect(navLink()).toHaveTextContent('14'))
    })

    test('a recruiter opens the job listing from a new application notification', async () => {
        const db = readDb()
        db.notifications = [{
            id: 'new-application-notification',
            application_id: 'application-1',
            job_id: 'job-102',
            type: 'new_application',
            title: 'New Job Application',
            message: 'A candidate has submitted an application for your job posting.',
            is_read: false,
            created_at: new Date().toISOString(),
        }]
        writeDb(db)

        const { user } = renderApp('/notifications', { role: 'recruiter' })
        const applicationLink = (await screen.findAllByRole('link', { name: 'View Application' }))
            .find((link) => link.getAttribute('href') === '/recruiter?jobId=job-102')
        await user.click(applicationLink)

        expect(await screen.findByRole('heading', { level: 1, name: 'Recruiter Workspace' })).toBeInTheDocument()
        expect(await screen.findByRole('heading', { level: 3, name: 'Software Engineering Intern (Winter)' })).toBeInTheDocument()
        expect(screen.queryByRole('heading', { level: 3, name: 'Junior Frontend Developer' })).not.toBeInTheDocument()
    })
})
