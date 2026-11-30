# CareerConnect

## Project Description

CareerConnect is a web platform that helps job seekers organize their job search in one place. Job seekers create a professional profile, manage their resumes, search and apply for jobs, and track every application from submission to offer. Recruiters post and manage jobs, review applicants, update application statuses and coordinate interviews.

## Identified Problem

Job seekers rely on many platforms and tools to manage their job search. This makes it hard to stay organized and to keep an accurate view of where each application stands.

## Proposed Solution

CareerConnect brings every job-search activity into one system: profile and resume, job search, applications, status tracking, notifications, interviews and AI assistance.

## Team Members

| Name | Role |
|---|---|
| Ariana Giami | Backend |
| Mujdeh Hosein Ali | Database |
| Cristina Isabel Cid | Frontend |
| Parsa Dalirirad | Backend |
| Alexi Galarneau | Frontend |
| Hatem Ibrahim | Database |

## Technologies

- **Frontend:** React 19, Vite, React Router
- **Backend:** Python, Flask
- **Database and authentication:** Supabase (PostgreSQL, Auth, Storage)
- **AI:** Google Gemini (resume feedback and job matching)
- **Testing:** pytest (backend), Vitest and React Testing Library (frontend), SQL acceptance tests (database)
- **CI:** GitHub Actions

## Features

**Sprint 1**
- Registration and login
- Profile management

**Sprint 2**
- Profile sections: experience, education and skills
- Profile picture and resume upload
- Job search with keyword, location, category and salary filters
- Job details
- Applying to a job and tracking application status (Applied, Under Review, Interview, Offered, Rejected)

**Sprint 3**
- Recruiter role chosen at sign-up
- Recruiter dashboard: create, edit, publish, close and archive postings
- Reviewing applicants and updating their status
- In-app and email notifications
- Application analytics and history dashboard
- Application deadlines, interview scheduling and reminders
- AI resume feedback

**Sprint 4**
- AI job matching based on the profile and resume
- Interview coordination: the recruiter proposes times, the candidate picks one, and both can message each other
- AI resume feedback finished and saved

## Setup Instructions

### Requirements

- Node.js 22 or later
- Python 3.12 or later
- Access to the team's Supabase project (ask a team member for the keys)

### 1. Clone the repository

```bash
git clone https://github.com/hatem-ibrahimm/soen341.git
cd soen341
npm install          # installs the Supabase command line tool
```

### 2. Backend

```bash
cd backend
python3 -m venv .venv
source .venv/bin/activate        # Windows: .venv\Scripts\activate
pip install -r requirements.txt
cp .env.example .env             # then fill in the values below
python -m src.main.app           # runs on http://127.0.0.1:5000
```

Values in `backend/.env`:

| Key | Where to find it |
|---|---|
| `SUPABASE_URL` | Supabase → Project Settings → API |
| `SUPABASE_KEY` | Supabase → Project Settings → API keys (publishable key) |
| `SUPABASE_SERVICE_KEY` | Supabase → Project Settings → API keys (secret key). Needed for uploads and recruiter sign-up |
| `DATABASE_URL` | Supabase → Connect → **Session pooler** connection string |
| `GEMINI_API_KEY` | Google AI Studio. Needed for AI resume feedback and job matching |
| `SMTP_HOST`, `SMTP_PORT`, `SMTP_USER`, `SMTP_PASSWORD` | Optional. Without them, email notifications are skipped |

Never commit `.env`.

### 3. Frontend

In a second terminal:

```bash
cd frontend
npm install
npm run dev          # http://localhost:5173, calls the backend through /api
```

To try the frontend without the backend, run `npm run dev:mock`. It uses sample data and a demo user.

### 4. Database

The schema lives in `supabase/migrations/`. To apply new migrations to the online database:

```bash
npx supabase login
npx supabase link --project-ref <project-ref>
npx supabase db push
```

## Running the Tests

| What | Command | Where |
|---|---|---|
| Backend unit tests | `python -m pytest tests/` | `backend/` |
| Frontend unit tests | `npm run test:unit` | `frontend/` |
| Frontend acceptance tests | `npm run test:acceptance` | `frontend/` |
| Frontend lint | `npm run lint` | `frontend/` |
| Database acceptance tests | paste `supabase/tests/sprint4_acceptance.sql` into the Supabase SQL Editor; every row must say PASS | Supabase |

GitHub Actions runs the backend tests, the database tests, and the frontend lint, tests and build on every push and pull request.
