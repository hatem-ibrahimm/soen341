import {request, USE_MOCK_API} from './apiClient.js'
import {delay, newId, readDb, writeDb} from './mockStore.js'
import {getUserId, getUserRole} from './session.js'

function findMockApplication(db, applicationId) {
    const application = (db.applications ?? []).find(
        (item) => String(item.id) === String(applicationId),
    )
    if (!application || application.status !== 'Interview') {
        throw new Error('Interview coordination not found.')
    }
    const job = (db.jobs ?? []).find(
        (item) => String(item.id) === String(application.job_id),
    )
    if (getUserRole() === 'recruiter' && job?.recruiter_id !== getUserId()) {
        throw new Error('Interview coordination not found.')
    }
    return { application, job }
}

function notifyMock(db, recipientId, applicationId, title, message) {
    db.notifications ??= []
    db.notifications.push({
        id: newId('notification'),
        user_id: recipientId,
        application_id: String(applicationId),
        type: 'interview_update',
        title,
        message,
        is_read: false,
        created_at: new Date().toISOString(),
    })
}

export async function getInterviewCoordination(applicationId) {
    if (USE_MOCK_API) {
        const db = readDb()
        const { job } = findMockApplication(db, applicationId)
        const coordination = db.interviewCoordination?.[applicationId] ?? {
            options: [],
            messages: [],
        }
        return delay({
            role: getUserRole() === 'recruiter' ? 'recruiter' : 'applicant',
            recruiter_id: job?.recruiter_id,
            job_title: job?.title ?? 'Interview',
            company: job?.company ?? job?.company_name ?? '',
            options: coordination.options,
            messages: coordination.messages,
        })
    }
    return request(`/api/applications/${encodeURIComponent(applicationId)}/interview`)
}

export async function proposeInterviewOptions(applicationId, options) {
    if (USE_MOCK_API) {
        if (getUserRole() !== 'recruiter') throw new Error('Only the recruiter can propose interview options.')
        if (!Array.isArray(options) || options.length !== 3 || new Set(options).size !== 3) {
            throw new Error('Provide exactly three different interview options.')
        }
        const db = readDb()
        const { application } = findMockApplication(db, applicationId)
        db.interviewCoordination ??= {}
        const coordination = db.interviewCoordination[applicationId] ?? {
            options: [],
            messages: [],
        }
        if (coordination.options.some((item) => item.is_final)) {
            throw new Error('The interview time has already been confirmed.')
        }
        coordination.options = options.map((proposedAt) => ({
            id: newId('option'),
            proposed_at: proposedAt,
            proposed_by: getUserId(),
            is_final: false,
            created_at: new Date().toISOString(),
        }))
        db.interviewCoordination[applicationId] = coordination
        notifyMock(
            db,
            application.applicant_id ?? getUserId(),
            applicationId,
            'Interview times proposed',
            'The recruiter proposed three interview times for you to choose from.',
        )
        writeDb(db)
        return delay(coordination.options)
    }
    return await request(
        `/api/applications/${encodeURIComponent(applicationId)}/interview/options`,
        {method: 'POST', body: {options}},
    )
}

export async function sendInterviewMessage(applicationId, message) {
    if (USE_MOCK_API) {
        const db = readDb()
        const { application } = findMockApplication(db, applicationId)
        db.interviewCoordination ??= {}
        const coordination = db.interviewCoordination[applicationId] ?? {
            options: [],
            messages: [],
        }
        const created = {
            id: newId('message'),
            sender_id: getUserId(),
            message,
            created_at: new Date().toISOString(),
        }
        coordination.messages.push(created)
        db.interviewCoordination[applicationId] = coordination
        const recipientId = getUserRole() === 'recruiter'
            ? application.applicant_id ?? getUserId()
            : db.jobs.find((job) => String(job.id) === String(application.job_id))?.recruiter_id ?? getUserId()
        notifyMock(db, recipientId, applicationId, 'New interview message', 'You received a new message about interview scheduling.')
        writeDb(db)
        return delay(created)
    }
    const data = await request(
        `/api/applications/${encodeURIComponent(applicationId)}/interview/messages`,
        { method: 'POST', body: { message } },
    )
    return data.message
}

export async function selectInterviewOption(applicationId, optionId) {
    if (USE_MOCK_API) {
        if (getUserRole() !== 'job_seeker') throw new Error('Only the job seeker can choose an interview time.')
        const db = readDb()
        const { application } = findMockApplication(db, applicationId)
        const coordination = db.interviewCoordination?.[applicationId]
        const option = coordination?.options.find((item) => String(item.id) === String(optionId))
        if (!option) throw new Error('Interview option not found.')
        if (coordination.options.length !== 3) throw new Error('The recruiter has not proposed three interview times.')
        if (coordination.options.some((item) => item.is_final)) throw new Error('An interview time has already been confirmed.')
        coordination.options = coordination.options.map((item) => ({
            ...item,
            is_final: String(item.id) === String(optionId),
        }))
        const recruiterId = db.jobs.find((job) => String(job.id) === String(application.job_id))?.recruiter_id ?? getUserId()
        notifyMock(db, recruiterId, applicationId, 'Interview time confirmed', 'The job seeker confirmed an interview time.')
        writeDb(db)
        return delay(option)
    }
    return await request(
        `/api/applications/${encodeURIComponent(applicationId)}/interview/options/${encodeURIComponent(optionId)}/final`,
        {method: 'PATCH'},
    )
}
