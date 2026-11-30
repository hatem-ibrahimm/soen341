import { Navigate, Route, Routes } from 'react-router-dom'

import HomePage from './components/HomePage.jsx'
import AppLayout from './components/layout/AppLayout.jsx'
import RequireAuth from './components/layout/RequireAuth.jsx'
import RequireRole from './components/layout/RequireRole.jsx'
import LoginForm from './components/LoginForm.jsx'
import RegistrationForm from './components/RegistrationForm.jsx'
import RecruiterDashboard from './components/RecruiterDashboard.jsx'
import RecruiterApplicantProfile from './components/RecruiterApplicantProfile.jsx'
import AnalyticsDashboardPage from './features/analytics/AnalyticsDashboardPage.jsx'
import ApplicationSubmittedPage from './features/applications/ApplicationSubmittedPage.jsx'
import ApplyPage from './features/applications/ApplyPage.jsx'
import MyApplicationsPage from './features/applications/MyApplicationsPage.jsx'
import InterviewCoordinationPage from './features/applications/InterviewCoordinationPage.jsx'
import NotificationsPage from './features/notifications/NotificationsPage.jsx'
import JobDetailsPlaceholderPage from './features/jobs/JobDetailsPlaceholderPage.jsx'
import JobsPlaceholderPage from './features/jobs/JobsPlaceholderPage.jsx'
import ProfilePage from './features/profile/ProfilePage.jsx'
import ResumeFeedbackPage from './features/resumeFeedback/ResumeFeedbackPage.jsx'
import JobMatchesPage from './features/jobMatching/JobMatchesPage.jsx'
import { getUserRole, isLoggedIn } from './services/session.js'

function App() {
    return (
        <Routes>
            {/* Public pages */}
            <Route
                path="/"
                element={
                    isLoggedIn()
                        ? <Navigate to={getUserRole() === 'recruiter' ? '/recruiter' : '/jobs'} replace />
                        : <HomePage />
                }
            />
            <Route path="/login" element={<LoginForm />} />
            <Route path="/register" element={<RegistrationForm />} />

            {/* Logged-in pages share the top bar with the profile circle */}
            <Route element={<RequireAuth />}>
                <Route element={<AppLayout />}>
                    <Route path="/jobs" element={<JobsPlaceholderPage/>} />
                    <Route path="/jobs/:jobId" element={<JobDetailsPlaceholderPage/>} />
                    <Route path="/profile" element={<ProfilePage />} />
                    <Route path="/notifications" element={<NotificationsPage />} />
                    <Route
                        path="/applications/:applicationId/interview"
                        element={<InterviewCoordinationPage />}
                    />
                    <Route
                        path="/recruiter"
                        element={
                            <RequireRole role="recruiter" redirectTo="/jobs">
                                <RecruiterDashboard />
                            </RequireRole>
                        }
                    />
                    <Route
                        path="/recruiter/applications/:applicationId/profile"
                        element={
                            <RequireRole role="recruiter" redirectTo="/jobs">
                                <RecruiterApplicantProfile />
                            </RequireRole>
                        }
                    />
                    <Route element={<RequireRole role="job_seeker" redirectTo="/recruiter" />}>
                        <Route path="/jobs/:jobId/apply" element={<ApplyPage />} />
                        <Route path="/applications" element={<MyApplicationsPage />} />
                        <Route path="/applications/:applicationId/submitted" element={<ApplicationSubmittedPage />} />
                    </Route>
                    {/* Sprint 3 */}
                    <Route
                        path="/dashboard"
                        element={
                            <RequireRole role="job_seeker" redirectTo="/recruiter">
                                <AnalyticsDashboardPage />
                            </RequireRole>
                        }
                    />
                    <Route path="/resume-feedback" element={<ResumeFeedbackPage />} />
                    {/* Sprint 4 */}
                    <Route path="/matches" element={<JobMatchesPage />} />
                </Route>
            </Route>
            <Route path="/profilemanagement" element={<Navigate to="/profile" replace />} />
            <Route path="*" element={<Navigate to="/" replace />} />
        </Routes>
    )
}

export default App