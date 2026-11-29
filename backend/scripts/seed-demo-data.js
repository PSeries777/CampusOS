import { config } from '../src/config/env.js';
import { openDatabase } from '../src/database/db.js';
import { runMigrations } from '../src/database/migrate.js';
import { hashPassword, verifyCredentials } from '../src/modules/auth/auth.service.js';
import { AuthenticationError } from '../src/utils/errors.js';
import { newId } from '../src/utils/ids.js';

const password = 'CampusOS-Demo-Only-2026!';
const courseCode = 'CAMPUSOS-DEMO-01';
const courseTitle = 'CampusOS Attendance Demo';
const accounts = [
  ['Demo Teacher', 'teacher.demo@campusos.test', 'teacher'],
  ['Aarav Demo', 'student1.demo@campusos.test', 'student'],
  ['Diya Demo', 'student2.demo@campusos.test', 'student'],
  ['Kabir Demo', 'student3.demo@campusos.test', 'student'],
];

async function main() {
  if (config.nodeEnv.trim().toLowerCase() === 'production') {
    throw new Error('Demo seeding is disabled in production.');
  }
  if (process.env.DATABASE_PATH?.trim() === ':memory:') {
    throw new Error('The demo requires a persistent DATABASE_PATH.');
  }

  const db = openDatabase(config.databasePath);
  try {
    const migrations = runMigrations(db);
    const findUser = db.prepare('SELECT id, role FROM users WHERE email = ?');
    const insertUser = db.prepare(
      'INSERT INTO users (id, full_name, email, password_hash, role) VALUES (?, ?, ?, ?, ?)',
    );
    const passwordHashes = await Promise.all(accounts.map(([, email]) =>
      findUser.get(email) ? null : hashPassword(password)));
    const result = db.transaction(() => {
      let createdUsers = 0;
      const [teacherId, ...studentIds] = accounts.map(([name, email, role], index) => {
        const existing = findUser.get(email);
        if (existing) {
          if (existing.role !== role) throw new Error(`Demo email ${email} belongs to role ${existing.role}; expected ${role}.`);
          return existing.id;
        }
        if (!passwordHashes[index]) throw new Error(`Demo account ${email} changed during setup. Rerun the seeder.`);
        const id = newId();
        insertUser.run(id, name, email, passwordHashes[index], role);
        createdUsers++;
        return id;
      });

      let course = db.prepare('SELECT id, title, teacher_id FROM courses WHERE course_code = ?').get(courseCode);
      const createdCourse = !course;
      if (course && course.teacher_id !== teacherId) {
        throw new Error(`Course ${courseCode} already belongs to a different teacher.`);
      }
      if (!course) {
        course = { id: newId(), title: courseTitle };
        db.prepare('INSERT INTO courses (id, course_code, title, teacher_id) VALUES (?, ?, ?, ?)')
          .run(course.id, courseCode, course.title, teacherId);
      }
      const enroll = db.prepare(
        'INSERT INTO enrollments (course_id, student_id) VALUES (?, ?) ON CONFLICT(course_id, student_id) DO NOTHING',
      );
      const createdEnrollments = studentIds.reduce((count, id) => count + enroll.run(course.id, id).changes, 0);
      return { course, createdCourse, createdUsers, createdEnrollments };
    }).immediate();

    console.log(`Database: ${config.databasePath}`);
    if (migrations.length) console.log(`Applied migrations: ${migrations.join(', ')}`);
    console.log(`Course: ${courseCode} - ${result.course.title} (teacher.demo@campusos.test)`);
    console.log('All three demo students are enrolled.');
    console.log(`Created: ${result.createdUsers} users, ${Number(result.createdCourse)} courses, ${result.createdEnrollments} enrollments.`);
    console.log(`Local demo password: ${password}`);
    for (const [, email, role] of accounts) {
      let note = '';
      try {
        await verifyCredentials(db, { email, password });
      } catch (error) {
        if (!(error instanceof AuthenticationError)) throw error;
        note = ' (existing password retained; use the current password)';
      }
      console.log(`  ${role}: ${email}${note}`);
    }
  } finally {
    db.close();
  }
}

main().catch((error) => {
  console.error(`Could not prepare CampusOS demo data: ${error.message}`);
  process.exitCode = 1;
});
