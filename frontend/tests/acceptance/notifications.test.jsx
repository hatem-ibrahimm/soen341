// Acceptance tests: Application status notifications (Sprint 3)
// Notifications are marked as read on page entry and can be cleared individually or together.
import { screen, waitFor } from '@testing-library/react'
import { readDb, writeDb } from '../../src/services/mockStore.js'
import { renderApp } from '../renderApp.jsx'

const navLink = () => screen.getByRole('link', { name: /^Notifications/ })

describe('Notifications', () => {
    test('opening the page marks notifications as read and updates the top-bar count', async () => {
        renderApp('/notifications')

        expect(await screen.findByRole('heading', { level: 1, name: 'Notifications' })).toBeInTheDocument()
        expect((await screen.findAllByRole('heading', { name: 'Application Status Updated' })).length).toBeGreaterThan(0)
        await waitFor(() => expect(navLink()).not.toHaveTextContent(/\d/))
        expect(screen.getAllByRole('listitem').every((item) => !item.className.includes('unread'))).toBe(true)
    })

    test('mark as read removes one notification and there is no delete button', async () => {
        const { user } = renderApp('/notifications')
        await waitFor(() => expect(navLink()).not.toHaveTextContent(/\d/))

        const [first] = await screen.findAllByRole('button', { name: 'Mark as read' })
        const beforeCount = screen.getAllByRole('listitem').length
        await user.click(first)

        await waitFor(() => expect(screen.getAllByRole('listitem').length).toBeLessThan(beforeCount))
        expect(screen.queryByRole('button', { name: /^Delete notification:/ })).not.toBeInTheDocument()
    })

    test('read all clears every notification', async () => {
        const { user } = renderApp('/notifications')
        await waitFor(() => expect(navLink()).not.toHaveTextContent(/\d/))

        await user.click(screen.getByRole('button', { name: 'Read all' }))

        await waitFor(() => {
            expect(screen.queryByRole('list')).not.toBeInTheDocument()
        })
        expect(await screen.findByText("You're all caught up")).toBeInTheDocument()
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
