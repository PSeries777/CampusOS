# CampusOS attendance presentation

## Prerequisites

- Windows PowerShell, Node.js 22.12+ in the 22.x series or Node.js 24, and npm.
- Run `npm ci` once in both `backend` and `frontend` if dependencies are missing.
- Configure `backend/.env` using the example. Set a valid random JWT secret, use local development on `127.0.0.1:8080`, and leave port 5173 free for the frontend. A configured `DATABASE_PATH` is resolved from `backend` when relative. Its default is `backend/data/sms.sqlite`.
- Install [DB Browser for SQLite](https://sqlitebrowser.org/dl/) to open the database visually. On Windows, you can use `winget install -e --id DBBrowserForSQLite.DBBrowserForSQLite`. For a portable installation, pass `-DbBrowserPath` with the executable path.
- Keep the demo local. The sample credentials are public and must stay off public tunnels and production deployments.

## Launch

From the repository root, run:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Start-CampusOS-Demo.ps1
```

The execution policy option applies to this process only. The launcher checks the ports, seeds the configured database, starts the Fastify and Vite development servers in separate windows, verifies the Vite API proxy, and opens the website and SQLite database. If a port is occupied, stop your own process or close your previous demo windows before rerunning.

## Demo sign-in

The initial password for each account is `CampusOS-Demo-Only-2026!`.

| Role | Email |
| --- | --- |
| Teacher | `teacher.demo@campusos.test` |
| Student | `student1.demo@campusos.test` |
| Student | `student2.demo@campusos.test` |
| Student | `student3.demo@campusos.test` |

Existing accounts keep their passwords. If the seeder flags a reused account, use its current password. The course is `CAMPUSOS-DEMO-01` (CampusOS Attendance Demo on first creation).

## Live sequence

Open the database path printed by the launcher using **File > Open Database Read Only** if it did not open automatically. In DB Browser's **Execute SQL** tab, load [Demo-Presentation.sql](Demo-Presentation.sql) and execute one numbered query at a time. Queries 1?3 show the accounts, course, and roster. Rerun queries 4 and 5 or refresh the table view after each website action to see the latest committed changes.

1. Sign in as the teacher, choose the demo course in **Attendance**, and start a session.
2. Run query 4 and show the new active session with a present count of zero. If a prior demo session is still active, end it first through the website.
3. Under the absent roster, click **Mark present** for a student.
4. Run query 5 and show the new record with the student's name, timestamp, and teacher manual entry as the source.
5. Click **Remove** beside that record and confirm in the website.
6. Rerun query 5 and show that the row is gone. Query 4 shows the reduced present count.
7. End the session in the website.
8. Rerun query 4 and show the closed state and end timestamp.

## Stop and back up

Press Ctrl+C in both server PowerShell windows, then close those windows and DB Browser. For a consistent backup with SQLite WAL, use SQLite's online backup API rather than copying only the live main file. From `backend`, set `CAMPUSOS_BACKUP_PATH` to a new absolute filename in an existing backup directory outside the project, then run:

```powershell
$env:CAMPUSOS_BACKUP_PATH = 'C:\Backups\campusos-before-demo.sqlite'
node --input-type=module -e "import { existsSync } from 'node:fs'; import { config } from './src/config/env.js'; import Database from 'better-sqlite3'; const target = process.env.CAMPUSOS_BACKUP_PATH; if (!target || existsSync(target)) throw Error('Choose a new backup file'); const db = new Database(config.databasePath, { readonly: true, fileMustExist: true }); try { await db.backup(target); } finally { db.close(); }"
```

Open the backup read-only to verify it. The backup is a database copy and does not include uploaded document files.
