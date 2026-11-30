import { useCallback, useEffect, useState } from 'react'
import { Link, useParams } from 'react-router-dom'
import { Alert, Card } from '../../components/common'
import { getUserId, getUserRole } from '../../services/session.js'
import {
    getInterviewCoordination,
    proposeInterviewOptions,
    selectInterviewOption,
    sendInterviewMessage,
} from '../../services/interviewCoordinationApi.js'
import styles from './InterviewCoordination.module.css'

const emptyOption = () => ({ id: `${Date.now()}-${Math.random()}`, value: '' })

function dateLabel(value) {
    return new Date(value).toLocaleString(undefined, {
        weekday: 'long',
        month: 'long',
        day: 'numeric',
        year: 'numeric',
        hour: 'numeric',
        minute: '2-digit',
    })
}

export default function InterviewCoordinationPage() {
    const { applicationId } = useParams()
    const [coordination, setCoordination] = useState(null)
    const [options, setOptions] = useState([emptyOption(), emptyOption(), emptyOption()])
    const [message, setMessage] = useState('')
    const [error, setError] = useState('')
    const [savingOptions, setSavingOptions] = useState(false)
    const [sendingMessage, setSendingMessage] = useState(false)
    const [finalizingId, setFinalizingId] = useState(null)

    const loadCoordination = useCallback(async () => {
        try {
            const result = await getInterviewCoordination(applicationId)
            setCoordination(result)
            setError('')
        } catch (requestError) {
            setError(requestError.message || 'Unable to load interview coordination.')
        }
    }, [applicationId])

    useEffect(() => {
        const initialLoad = window.setTimeout(loadCoordination, 0)
        const interval = window.setInterval(loadCoordination, 20_000)
        return () => {
            window.clearTimeout(initialLoad)
            window.clearInterval(interval)
        }
    }, [loadCoordination])

    async function submitOptions(event) {
        event.preventDefault()
        const selected = options.map((item) => item.value).filter(Boolean)
        if (selected.length !== 3) {
            setError('Provide exactly three interview times.')
            return
        }
        if (new Set(selected).size !== 3) {
            setError('Each interview time must be different.')
            return
        }
        setSavingOptions(true)
        setError('')
        try {
            await proposeInterviewOptions(
                applicationId,
                selected.map((value) => new Date(value).toISOString()),
            )
            await loadCoordination()
        } catch (requestError) {
            setError(requestError.message || 'Unable to submit interview options.')
        } finally {
            setSavingOptions(false)
        }
    }

    async function submitMessage(event) {
        event.preventDefault()
        if (!message.trim()) return
        setSendingMessage(true)
        setError('')
        try {
            await sendInterviewMessage(applicationId, message.trim())
            setMessage('')
            await loadCoordination()
        } catch (requestError) {
            setError(requestError.message || 'Unable to send your message.')
        } finally {
            setSendingMessage(false)
        }
    }

    async function confirmOption(optionId) {
        setFinalizingId(optionId)
        setError('')
        try {
            await selectInterviewOption(applicationId, optionId)
            await loadCoordination()
        } catch (requestError) {
            setError(requestError.message || 'Unable to confirm this interview time.')
        } finally {
            setFinalizingId(null)
        }
    }

    if (!coordination && !error) return <p role="status">Loading interview coordination…</p>
    if (!coordination) {
        return (
            <div className={styles.page}>
                <Alert tone="error">{error || 'Interview coordination is unavailable.'}</Alert>
                <Link to={getUserRole() === 'recruiter' ? '/recruiter' : '/applications'}>
                    {getUserRole() === 'recruiter' ? 'Recruiter Workspace' : 'My Applications'}
                </Link>
            </div>
        )
    }

    const isApplicant = coordination.role === 'applicant'
    const finalOption = coordination.options.find((item) => item.is_final)
    const hasRecruiterOptions = coordination.options.length === 3 &&
        coordination.options.every((item) => String(item.proposed_by) === String(coordination.recruiter_id))
    const canPropose = !isApplicant && !finalOption && !hasRecruiterOptions
    const canSelect = isApplicant && !finalOption && coordination.options.length === 3
    const backPath = isApplicant ? '/applications' : '/recruiter'

    return (
        <div className={styles.page}>
            <header className={styles.header}>
                <div>
                    <Link to={backPath}>{isApplicant ? 'My Applications' : '← Recruiter Workspace'}</Link>
                    <h1>Interview scheduling</h1>
                    <p>{coordination.job_title}{coordination.company && ` · ${coordination.company}`}</p>
                </div>
                <span className={styles.roleTag}>{isApplicant ? 'Job seeker' : 'Recruiter'}</span>
            </header>
            {error && <Alert tone="error">{error}</Alert>}
            {finalOption && (
                <Card className={styles.confirmed}>
                    <strong>Interview time confirmed by the job seeker</strong>
                    <p>{dateLabel(finalOption.proposed_at)}</p>
                </Card>
            )}
            <div className={styles.columns}>
                <Card className={styles.card}>
                    <h2>Proposed interview times</h2>
                    <p className={styles.muted}>
                        {isApplicant
                            ? 'Choose one of the three times proposed by the recruiter to confirm your interview.'
                            : 'Suggest three different dates and times. The job seeker will choose one to confirm.'}
                    </p>
                    {coordination.options.length ? (
                        <ul className={styles.optionList}>
                            {coordination.options.map((option) => (
                                <li key={option.id} className={option.is_final ? styles.finalOption : ''}>
                                    <span>{dateLabel(option.proposed_at)}</span>
                                    {option.is_final ? (
                                        <strong>Confirmed</strong>
                                    ) : canSelect ? (
                                        <button
                                            type="button"
                                            disabled={Boolean(finalizingId)}
                                            onClick={() => confirmOption(option.id)}
                                        >
                                            {finalizingId === option.id ? 'Confirming…' : 'Choose this time'}
                                        </button>
                                    ) : (
                                        <small>{isApplicant ? 'Waiting for recruiter times' : 'Awaiting job seeker selection'}</small>
                                    )}
                                </li>
                            ))}
                        </ul>
                    ) : (
                        <p className={styles.empty}>No times have been suggested yet.</p>
                    )}
                    {canPropose && (
                        <form className={styles.optionForm} onSubmit={submitOptions}>
                            <h3>Propose three interview times</h3>
                            {options.map((option, index) => (
                                <label key={option.id}>
                                    Date and time {index + 1}
                                    <input
                                        type="datetime-local"
                                        required
                                        value={option.value}
                                        onChange={(event) => setOptions((current) =>
                                            current.map((item) => item.id === option.id
                                                ? { ...item, value: event.target.value }
                                                : item),
                                        )}
                                    />
                                </label>
                            ))}
                            <button
                                type="submit"
                                disabled={savingOptions || options.filter((item) => item.value).length !== 3}
                            >
                                {savingOptions ? 'Sending…' : 'Send three interview times'}
                            </button>
                        </form>
                    )}
                    {!isApplicant && hasRecruiterOptions && !finalOption && (
                        <p className={styles.empty}>Three times sent. Waiting for the job seeker to choose one.</p>
                    )}
                    {isApplicant && coordination.options.length > 0 && coordination.options.length !== 3 && !finalOption && (
                        <p className={styles.empty}>The recruiter is preparing three interview times.</p>
                    )}
                </Card>
                <Card className={styles.card}>
                    <h2>Chat</h2>
                    <div className={styles.messages} aria-live="polite">
                        {coordination.messages.length ? coordination.messages.map((item) => (
                            <article
                                key={item.id}
                                className={String(item.sender_id) === String(getUserId())
                                    ? styles.ownMessage
                                    : styles.otherMessage}
                            >
                                <p>{item.message}</p>
                                <time dateTime={item.created_at}>{dateLabel(item.created_at)}</time>
                            </article>
                        )) : <p className={styles.empty}>Use this chat to coordinate details with each other.</p>}
                    </div>
                    <form className={styles.messageForm} onSubmit={submitMessage}>
                        <label htmlFor="interview-message">Message</label>
                        <textarea
                            id="interview-message"
                            value={message}
                            maxLength={2000}
                            onChange={(event) => setMessage(event.target.value)}
                            required
                        />
                        <button type="submit" disabled={sendingMessage || !message.trim()}>
                            {sendingMessage ? 'Sending…' : 'Send message'}
                        </button>
                    </form>
                </Card>
            </div>
        </div>
    )
}
