import { useEffect, useState } from 'react'
import { Link } from 'react-router-dom'
import { Alert, Card, EmptyState } from '../../components/common'
import { deleteNotification, listNotifications, markNotificationRead } from '../../services/notificationsApi.js'
import { timeAgo } from '../../services/format.js'
import { getUserRole } from '../../services/session.js'
import styles from './Notifications.module.css'

export default function NotificationsPage() {
    const [notifications, setNotifications] = useState(null)
    const [error, setError] = useState('')
    const [actionError, setActionError] = useState('')
    const [retryCount, setRetryCount] = useState(0)

    useEffect(() => {
        let active = true
        const load = () => {
            listNotifications()
                .then((items) => {
                    if (active) {
                        setNotifications(items)
                        setError('')
                        const unread = items.filter((item) => !item.is_read)
                        if (unread.length > 0) {
                            Promise.allSettled(
                                unread.map((item) => markNotificationRead(item.id)),
                            ).then((results) => {
                                if (!active) return

                                const readIds = new Set(
                                    results.flatMap((result, index) =>
                                        result.status === 'fulfilled' ? [unread[index].id] : [],
                                    ),
                                )
                                if (readIds.size > 0) {
                                    setNotifications((current) =>
                                        current.map((item) =>
                                            readIds.has(item.id) ? { ...item, is_read: true } : item,
                                        ),
                                    )
                                    window.dispatchEvent(new Event('notifications:updated'))
                                }
                                const failed = results.find((result) => result.status === 'rejected')
                                setActionError(
                                    failed?.reason?.message || (failed ? 'Unable to mark notifications as read.' : ''),
                                )
                            })
                        }
                    }
                })
                .catch((requestError) => {
                    if (active) setError(requestError.message || 'Unable to load notifications.')
                })
        }

        load()
        const interval = window.setInterval(load, 30_000)
        return () => {
            active = false
            window.clearInterval(interval)
        }
    }, [retryCount])

    async function markAsRead(notificationId) {
        setActionError('')
        try {
            await deleteNotification(notificationId)
            setNotifications((items) =>
                items.filter((item) => item.id !== notificationId),
            )
            window.dispatchEvent(new Event('notifications:updated'))
        } catch (requestError) {
            setActionError(requestError.message || 'Unable to clear this notification.')
        }
    }

    async function readAll() {
        if (!notifications?.length) return
        setActionError('')
        const results = await Promise.allSettled(
            notifications.map((item) => deleteNotification(item.id)),
        )
        const removedIds = new Set(
            results.flatMap((result, index) =>
                result.status === 'fulfilled' ? [notifications[index].id] : [],
            ),
        )
        if (removedIds.size > 0) {
            setNotifications((items) => items.filter((item) => !removedIds.has(item.id)))
            window.dispatchEvent(new Event('notifications:updated'))
        }
        const failed = results.find((result) => result.status === 'rejected')
        if (failed) setActionError(failed.reason?.message || 'Unable to clear all notifications.')
    }

    function retry() {
        setNotifications(null)
        setError('')
        setRetryCount((count) => count + 1)
    }

    return (
        <div className={styles.page}>
            <header className={styles.header}>
                <div>
                    <h1>Notifications</h1>
                    <p>Updates about your job applications appear here.</p>
                </div>
                <div className={styles.headerActions}>
                    <button
                        type="button"
                        className={styles.headerAction}
                        onClick={readAll}
                        disabled={!notifications?.length}
                    >
                        Read all
                    </button>
                </div>
            </header>

            {actionError && <Alert tone="error">{actionError}</Alert>}
            {error && notifications !== null && <Alert tone="error">{error}</Alert>}
            <Card className={styles.card}>
                {notifications === null ? (
                    error ? (
                        <div className={styles.message}>
                            <Alert tone="error">{error}</Alert>
                            <button type="button" onClick={retry}>
                                Retry
                            </button>
                        </div>
                    ) : (
                        <p className={styles.message} role="status">Loading notifications…</p>
                    )
                ) : notifications.length === 0 ? (
                    <EmptyState title="You're all caught up">
                        Application status updates will show here when they arrive.
                    </EmptyState>
                ) : (
                    <ul className={styles.list}>
                        {notifications.map((notification, notificationIndex) => (
                            <li
                                key={`${notification.id}-${notificationIndex}`}
                                className={`${styles.item} ${notification.is_read ? '' : styles.unread}`}
                            >
                                <span className={styles.indicator} aria-hidden="true" />
                                <div className={styles.content}>
                                    <div className={styles.titleRow}>
                                        <h2>{notification.title}</h2>
                                        <time dateTime={notification.created_at}>
                                            {timeAgo(notification.created_at)}
                                        </time>
                                    </div>
                                    <p>{notification.message}</p>
                                    <div className={styles.actions}>
                                        {notification.application_id && (
                                            getUserRole() === 'recruiter' &&
                                            notification.type === 'new_application' &&
                                            notification.job_id ? (
                                                <Link to={`/recruiter?jobId=${encodeURIComponent(notification.job_id)}`}>
                                                    View Application
                                                </Link>
                                            ) : notification.type?.startsWith('interview') ? (
                                                <Link to={`/applications/${encodeURIComponent(notification.application_id)}/interview`}>
                                                    Open interview page
                                                </Link>
                                            ) : (
                                                <Link to={`/applications?highlight=${encodeURIComponent(notification.application_id)}`}>
                                                    View Application
                                                </Link>
                                            )
                                        )}
                                        <button
                                            type="button"
                                            onClick={() => markAsRead(notification.id)}
                                        >
                                            Mark as read
                                        </button>
                                    </div>
                                </div>
                            </li>
                        ))}
                    </ul>
                )}
            </Card>
        </div>
    )
}
