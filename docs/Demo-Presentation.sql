-- Run one SELECT at a time in DB Browser's Execute SQL tab.
-- 1. Demo accounts
SELECT full_name, email, role
FROM users
WHERE email IN ('teacher.demo@campusos.test', 'student1.demo@campusos.test',
                'student2.demo@campusos.test', 'student3.demo@campusos.test')
ORDER BY CASE role WHEN 'teacher' THEN 0 ELSE 1 END, email;

-- 2. Course and teacher
SELECT c.course_code, c.title, u.full_name AS teacher, u.email AS teacher_email
FROM courses AS c JOIN users AS u ON u.id = c.teacher_id
WHERE c.course_code = 'CAMPUSOS-DEMO-01';

-- 3. Course roster
SELECT u.full_name, u.email, e.enrolled_at
FROM enrollments AS e
JOIN courses AS c ON c.id = e.course_id
JOIN users AS u ON u.id = e.student_id
WHERE c.course_code = 'CAMPUSOS-DEMO-01'
ORDER BY u.full_name;

-- 4. Sessions and present counts (including sessions with zero records)
SELECT s.id AS session_id, s.started_at, s.ended_at,
       CASE s.is_active WHEN 1 THEN 'Active' ELSE 'Closed' END AS status,
       COUNT(r.id) AS present_count
FROM attendance_sessions AS s
JOIN courses AS c ON c.id = s.course_id
LEFT JOIN attendance_records AS r ON r.session_id = s.id
WHERE c.course_code = 'CAMPUSOS-DEMO-01'
GROUP BY s.id, s.started_at, s.ended_at, s.is_active
ORDER BY s.started_at DESC, s.id;

-- 5. Attendance records without exposing device fingerprints
SELECT s.id AS session_id, u.full_name AS student, r.punched_at,
       CASE WHEN substr(r.device_fingerprint, 1, 7) = 'manual:'
            THEN 'Teacher manual entry' ELSE 'Student check-in' END AS attendance_source
FROM attendance_records AS r
JOIN attendance_sessions AS s ON s.id = r.session_id
JOIN courses AS c ON c.id = s.course_id
JOIN users AS u ON u.id = r.student_id
WHERE c.course_code = 'CAMPUSOS-DEMO-01'
ORDER BY r.punched_at DESC, r.id;
