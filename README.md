# CampusOS

CampusOS is a DBMS course project for managing courses, enrollments, attendance, materials, and assessment scores from one web app.

| Role | What you can do |
| --- | --- |
| Admin | Create teacher and student accounts, assign teachers to courses, and manage course rosters. |
| Teacher | Find and enroll students, run live attendance sessions, share course materials, and record assessment scores. |
| Student | Check in with a session code and view your attendance history, course materials, and individual results. |

## Local attendance presentation (Windows)

This is the recommended setup for a classroom demonstration using the **persistent SQLite database**. It is different from the integration-test fixture, which uses an in-memory database.

### One-time setup

Install Node.js 24 with npm and DB Browser for SQLite. From the repository root, install each project's dependencies:

```powershell
cd backend
npm ci
```

Create `.env` only if it does not already exist. Do not overwrite an existing environment file:

```powershell
if (-not (Test-Path .env)) { Copy-Item .env.example .env }
```

Generate a JWT secret:

```powershell
node -e "console.log(require('node:crypto').randomBytes(32).toString('hex'))"
```

Copy the generated value into `JWT_SECRET` in `backend/.env`. Keep `.env` private and out of Git.

Create the first administrator account once on a new database:

```powershell
npm run db:seed
```

Skip this step if an administrator already exists. Then install the frontend dependencies:

```powershell
cd ..\frontend
npm ci
cd ..
```

### Start the complete presentation

From the repository root, run:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\scripts\Start-CampusOS-Demo.ps1"
```

The launcher prepares the dedicated demo accounts/course, starts the persistent Fastify backend and React frontend, opens CampusOS in the browser, and attempts to open DB Browser with the same SQLite database.

- Website: http://127.0.0.1:5173/
- Backend health: http://127.0.0.1:8080/api/health
- Persistent database: `backend/data/sms.sqlite` (unless `DATABASE_PATH` is set in `.env`)
- SQL presentation queries: [docs/Demo-Presentation.sql](docs/Demo-Presentation.sql)
- Full presentation runbook: [docs/DEMO-RUNBOOK.md](docs/DEMO-RUNBOOK.md)
- Launcher: [scripts/Start-CampusOS-Demo.ps1](scripts/Start-CampusOS-Demo.ps1)
- Demo seeder: [backend/scripts/seed-demo-data.js](backend/scripts/seed-demo-data.js)

Install DB Browser for SQLite if needed:

```powershell
winget install -e --id DBBrowserForSQLite.DBBrowserForSQLite
```

Open the resolved database path printed by the launcher via **File > Open Database Read Only** if it did not open automatically. Use **Execute SQL** and run the read-only queries in `docs/Demo-Presentation.sql`. After each attendance action in CampusOS, rerun the relevant query or refresh the table to see the committed changes.

### Demo sign-in

Use `CampusOS-Demo-Only-2026!` for the four local classroom accounts below. Reused accounts keep their existing passwords. If the seeder flags an account, use its current password.

| Role | Email |
| --- | --- |
| Teacher | `teacher.demo@campusos.test` |
| Student | `student1.demo@campusos.test` |
| Student | `student2.demo@campusos.test` |
| Student | `student3.demo@campusos.test` |

Select `CAMPUSOS-DEMO-01` (CampusOS Attendance Demo).

### Suggested attendance demonstration

1. Sign in as the demo teacher and open the demo course's Attendance page.
2. Start an attendance session. Query `attendance_sessions` to show the new session.
3. Mark one of the enrolled demo students present. Query `attendance_records` to show the inserted record.
4. Remove that attendance entry and rerun the query to show the deleted record.
5. End the session and rerun query 4 to show the updated closed status and end timestamp.

The seeder creates demo accounts, one course, and its enrollments; it does **not** create fake attendance sessions or attendance records. Use the website to generate the attendance changes during the demonstration.

Keep the backend and frontend windows open during the presentation. Stop each server with `Ctrl+C`. Do not open the same SQLite database in multiple CampusOS backend instances. Use the SQLite online backup command in the [runbook](docs/DEMO-RUNBOOK.md#stop-and-back-up) to capture a consistent copy, including committed WAL data.

**Security:** Demo accounts and passwords are for local classroom demonstrations only. Never reuse demo credentials in production or publish real student information.

## Automated tests

The integration-test fixture is separate from the persistent presentation setup. To run it, follow [CONTRIBUTING.md](CONTRIBUTING.md#run-the-checks). The fixture uses an isolated in-memory database and resets when its test server restarts; do not use `npm run test:server` as the persistent presentation backend.

## Screenshots

![Teacher attendance screen showing the session code and one student present](docs/screenshots/attendance.jpg)

![Teacher Marks screen showing a saved assessment score for a demo student](docs/screenshots/marks.jpg)

## Project layout

| Path | Contents |
| --- | --- |
| [frontend/](frontend/README.md) | React, TypeScript, and Vite application |
| [backend/](backend/README.md) | Fastify API and SQLite migrations |
| [docs/](docs/architecture.md) | Architecture, demo guide, and project history |
| [scripts/](scripts/) | Local presentation launch scripts |

See the [contribution guide](CONTRIBUTING.md), [changelog](CHANGELOG.md), and [project history](docs/project-history/README.md).
