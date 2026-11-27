-- =============================================================================
--  GenAI-Based Assignment Evaluation and Feedback System  -  MySQL 8.x schema
--  Database: genai_assignment_evaluation
--
--  How to run (MySQL Workbench or command line):  run this whole file ONCE on a
--  fresh server. To start again, uncomment the DROP DATABASE line below.
--
--  The sample records at the bottom are DEMO data only (demo names, demo
--  passwords). Delete them or change the passwords before any real use.
--    admin    / Admin@123      teacher1 / Teacher@123
--    student1 / Student@123    student2 / Student@123
-- =============================================================================
-- DROP DATABASE IF EXISTS genai_assignment_evaluation;
CREATE DATABASE IF NOT EXISTS genai_assignment_evaluation CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE genai_assignment_evaluation;

-- 1. users: login accounts for all three roles (passwords are stored only as hashes)
CREATE TABLE IF NOT EXISTS users (
    user_id INT NOT NULL AUTO_INCREMENT,
    username VARCHAR(50) NOT NULL,
    email VARCHAR(120) NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    role ENUM('admin','teacher','student') NOT NULL,
    is_active TINYINT(1) NOT NULL DEFAULT 1,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (user_id),
    CONSTRAINT uq_users_username UNIQUE (username),
    CONSTRAINT uq_users_email UNIQUE (email)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 2. students: student profile (one row per student user)
CREATE TABLE IF NOT EXISTS students (
    student_id INT NOT NULL AUTO_INCREMENT,
    user_id INT NOT NULL,
    full_name VARCHAR(100) NOT NULL,
    usn VARCHAR(30) NOT NULL,
    department VARCHAR(80) NULL,
    semester TINYINT NULL,
    PRIMARY KEY (student_id),
    CONSTRAINT uq_students_user UNIQUE (user_id),
    CONSTRAINT uq_students_usn UNIQUE (usn),
    CONSTRAINT fk_students_user FOREIGN KEY (user_id) REFERENCES users (user_id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 3. teachers: teacher profile (one row per teacher user)
CREATE TABLE IF NOT EXISTS teachers (
    teacher_id INT NOT NULL AUTO_INCREMENT,
    user_id INT NOT NULL,
    full_name VARCHAR(100) NOT NULL,
    employee_id VARCHAR(30) NOT NULL,
    department VARCHAR(80) NULL,
    PRIMARY KEY (teacher_id),
    CONSTRAINT uq_teachers_user UNIQUE (user_id),
    CONSTRAINT uq_teachers_employee UNIQUE (employee_id),
    CONSTRAINT fk_teachers_user FOREIGN KEY (user_id) REFERENCES users (user_id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 4. subjects: subjects owned by a teacher
CREATE TABLE IF NOT EXISTS subjects (
    subject_id INT NOT NULL AUTO_INCREMENT,
    teacher_id INT NOT NULL,
    subject_code VARCHAR(20) NOT NULL,
    subject_name VARCHAR(120) NOT NULL,
    semester TINYINT NULL,
    PRIMARY KEY (subject_id),
    CONSTRAINT uq_subject_teacher_code UNIQUE (teacher_id, subject_code),
    CONSTRAINT fk_subjects_teacher FOREIGN KEY (teacher_id) REFERENCES teachers (teacher_id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 5. assignments: an assignment belongs to a subject; max_marks = sum of its question marks
CREATE TABLE IF NOT EXISTS assignments (
    assignment_id INT NOT NULL AUTO_INCREMENT,
    subject_id INT NOT NULL,
    title VARCHAR(150) NOT NULL,
    description TEXT NULL,
    max_marks DECIMAL(5,2) NOT NULL,
    deadline DATETIME NOT NULL,
    status ENUM('draft','published','closed') NOT NULL DEFAULT 'draft',
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (assignment_id),
    CONSTRAINT chk_assignments_marks CHECK (max_marks > 0),
    CONSTRAINT fk_assignments_subject FOREIGN KEY (subject_id) REFERENCES subjects (subject_id) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 6. assignment_questions: questions with the teacher's reference answers
CREATE TABLE IF NOT EXISTS assignment_questions (
    question_id INT NOT NULL AUTO_INCREMENT,
    assignment_id INT NOT NULL,
    question_no TINYINT NOT NULL,
    question_text TEXT NOT NULL,
    reference_answer TEXT NOT NULL,
    max_marks DECIMAL(5,2) NOT NULL,
    PRIMARY KEY (question_id),
    CONSTRAINT uq_question_no UNIQUE (assignment_id, question_no),
    CONSTRAINT fk_questions_assignment FOREIGN KEY (assignment_id) REFERENCES assignments (assignment_id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 7. evaluation_rubrics: marking criteria for an assignment (weights add up to the maximum marks)
CREATE TABLE IF NOT EXISTS evaluation_rubrics (
    rubric_id INT NOT NULL AUTO_INCREMENT,
    assignment_id INT NOT NULL,
    criterion_name VARCHAR(100) NOT NULL,
    description TEXT NULL,
    weight_marks DECIMAL(5,2) NOT NULL,
    PRIMARY KEY (rubric_id),
    CONSTRAINT uq_rubric_name UNIQUE (assignment_id, criterion_name),
    CONSTRAINT fk_rubrics_assignment FOREIGN KEY (assignment_id) REFERENCES assignments (assignment_id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 8. submissions: a student's uploaded answer and its extracted text
CREATE TABLE IF NOT EXISTS submissions (
    submission_id INT NOT NULL AUTO_INCREMENT,
    assignment_id INT NOT NULL,
    student_id INT NOT NULL,
    stored_file_name VARCHAR(255) NOT NULL,
    file_type ENUM('pdf','docx') NOT NULL,
    extracted_text MEDIUMTEXT NULL,
    status ENUM('submitted','evaluation_failed','pending_review','approved','rejected_file') NOT NULL DEFAULT 'submitted',
    submitted_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (submission_id),
    CONSTRAINT uq_submission_once UNIQUE (assignment_id, student_id),
    CONSTRAINT fk_submissions_assignment FOREIGN KEY (assignment_id) REFERENCES assignments (assignment_id) ON DELETE RESTRICT,
    CONSTRAINT fk_submissions_student FOREIGN KEY (student_id) REFERENCES students (student_id) ON DELETE CASCADE,
    KEY idx_submissions_status (status)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 9. evaluations: every AI evaluation run (history). Marks here are only SUGGESTIONS.
CREATE TABLE IF NOT EXISTS evaluations (
    evaluation_id INT NOT NULL AUTO_INCREMENT,
    submission_id INT NOT NULL,
    run_number INT NOT NULL,
    relevance_score DECIMAL(4,1) NULL,
    completeness_score DECIMAL(4,1) NULL,
    conceptual_score DECIMAL(4,1) NULL,
    explanation_score DECIMAL(4,1) NULL,
    suggested_marks DECIMAL(5,2) NULL,
    criterion_scores JSON NULL,
    correct_concepts JSON NULL,
    missing_concepts JSON NULL,
    mistakes JSON NULL,
    integrity_flags JSON NULL,
    model_name VARCHAR(80) NOT NULL,
    status ENUM('success','failed') NOT NULL,
    error_message VARCHAR(255) NULL,
    evaluated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (evaluation_id),
    CONSTRAINT uq_eval_run UNIQUE (submission_id, run_number),
    CONSTRAINT fk_eval_submission FOREIGN KEY (submission_id) REFERENCES submissions (submission_id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 10. feedback: AI draft feedback and the teacher's final feedback text
CREATE TABLE IF NOT EXISTS feedback (
    feedback_id INT NOT NULL AUTO_INCREMENT,
    evaluation_id INT NOT NULL,
    strengths TEXT NULL,
    weaknesses TEXT NULL,
    ai_feedback TEXT NULL,
    improvement_suggestions TEXT NULL,
    teacher_feedback TEXT NULL,
    PRIMARY KEY (feedback_id),
    CONSTRAINT uq_feedback_eval UNIQUE (evaluation_id),
    CONSTRAINT fk_feedback_eval FOREIGN KEY (evaluation_id) REFERENCES evaluations (evaluation_id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 11. marks: the teacher's final decision. Students see a row only when is_published = 1.
CREATE TABLE IF NOT EXISTS marks (
    mark_id INT NOT NULL AUTO_INCREMENT,
    submission_id INT NOT NULL,
    evaluation_id INT NOT NULL,
    approved_by INT NOT NULL,
    suggested_marks DECIMAL(5,2) NULL,
    final_marks DECIMAL(5,2) NOT NULL,
    is_published TINYINT(1) NOT NULL DEFAULT 0,
    approved_at DATETIME NULL,
    PRIMARY KEY (mark_id),
    CONSTRAINT uq_marks_submission UNIQUE (submission_id),
    CONSTRAINT chk_marks_final CHECK (final_marks >= 0),
    CONSTRAINT fk_marks_submission FOREIGN KEY (submission_id) REFERENCES submissions (submission_id) ON DELETE CASCADE,
    CONSTRAINT fk_marks_eval FOREIGN KEY (evaluation_id) REFERENCES evaluations (evaluation_id) ON DELETE RESTRICT,
    CONSTRAINT fk_marks_teacher FOREIGN KEY (approved_by) REFERENCES teachers (teacher_id) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 12. audit_logs: who did what and when (supports accountability)
CREATE TABLE IF NOT EXISTS audit_logs (
    log_id BIGINT NOT NULL AUTO_INCREMENT,
    user_id INT NULL,
    action VARCHAR(80) NOT NULL,
    entity_type VARCHAR(40) NULL,
    entity_id INT NULL,
    details VARCHAR(500) NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (log_id),
    CONSTRAINT fk_audit_user FOREIGN KEY (user_id) REFERENCES users (user_id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- =============================================================================
--  DEMO SAMPLE RECORDS
-- =============================================================================
INSERT INTO users (user_id, username, email, password_hash, role, is_active) VALUES
 (1, 'admin',    'admin@example.com',    'pbkdf2:sha256:1000000$2stgBpPgr4aH1U1H$e6d88edb02150cacd9b7049993df40874fed969ae77595de1c5971d6d926dd32',   'admin',   1),
 (2, 'teacher1', 'teacher1@example.com', 'pbkdf2:sha256:1000000$jnxFqWgMADjHTlkY$e948ec91ad76d2efab177ed39b3814b9d0122bc056b24fee36b2623c4d012c0f', 'teacher', 1),
 (3, 'student1', 'student1@example.com', 'pbkdf2:sha256:1000000$WAIlnKuIfdn8hk6X$1bcb214bb19ecc9ba9eb117ee34873a74de4d726d480559f1cbb344a4a63226a',      'student', 1),
 (4, 'student2', 'student2@example.com', 'pbkdf2:sha256:1000000$zD8bnJ11hTmpz0ow$992b78ec89772abe4aa72fc24fcc1cddfc1e67ae014de4a770d52734bc353397',      'student', 1);

INSERT INTO teachers (teacher_id, user_id, full_name, employee_id, department) VALUES
 (1, 2, 'Demo Teacher', 'EMP001', 'MCA');

INSERT INTO students (student_id, user_id, full_name, usn, department, semester) VALUES
 (1, 3, 'Demo Student One', 'USN001', 'MCA', 3),
 (2, 4, 'Demo Student Two', 'USN002', 'MCA', 3);

INSERT INTO subjects (subject_id, teacher_id, subject_code, subject_name, semester) VALUES
 (1, 1, 'MCA301', 'Data Structures', 3);

INSERT INTO assignments (assignment_id, subject_id, title, description, max_marks, deadline, status) VALUES
 (1, 1, 'Stack Data Structure', 'Answer the question in your own words and upload a PDF or DOCX file.', 10.00, '2027-12-31 23:59:00', 'published');

INSERT INTO assignment_questions (question_id, assignment_id, question_no, question_text, reference_answer, max_marks) VALUES
 (1, 1, 1, 'Explain the stack data structure. Describe the LIFO principle, the main stack operations and give one real-world application.',
  'A stack is a linear data structure in which insertion and deletion happen at one end only, called the top. It follows the Last-In-First-Out (LIFO) principle: the element added most recently is the first to be removed. The main operations are push (add an element to the top), pop (remove the top element) and peek or top (read the top element without removing it); isEmpty and isFull check the state of the stack. A stack can be implemented using an array or a linked list. Applications include function call management (the call stack), undo operations in editors, expression evaluation, balanced-parentheses checking and backtracking.', 10.00);

INSERT INTO evaluation_rubrics (rubric_id, assignment_id, criterion_name, description, weight_marks) VALUES
 (1, 1, 'Conceptual correctness', 'Correct definition of a stack and of the LIFO principle', 4.00),
 (2, 1, 'Completeness', 'Covers push, pop, peek, implementation and at least one application', 3.00),
 (3, 1, 'Clarity of explanation', 'Clear, organised explanation in the student''s own words', 2.00),
 (4, 1, 'Relevance', 'The answer stays on the question asked', 1.00);

-- student1: already evaluated and approved (sample data, NOT generated by an LLM)
INSERT INTO submissions (submission_id, assignment_id, student_id, stored_file_name, file_type, extracted_text, status, submitted_at) VALUES
 (1, 1, 1, 'sample_student1.pdf', 'pdf', 'A stack is a linear data structure where elements are added and removed only from one end, which is called the top. It works on the LIFO principle, meaning Last In First Out: the item that was inserted most recently is the first item to come out. The basic operations are push, which places a new element on the top, pop, which removes the top element, and peek, which lets us look at the top element without removing it. We also use isEmpty to check whether the stack has no elements. A stack can be built using an array or using a linked list. A common real-world use is the function call stack in programs, and text editors use a stack to support undo.', 'approved', '2026-11-20 10:15:00'),
 (2, 1, 2, 'sample_student2.pdf', 'pdf', 'A stack is a data structure used in programming. You can put items in it and take items out. It is like a pile of plates. The operation to put an item is called push and to take an item is called pop. Stacks are used in computers.', 'submitted', '2026-11-21 09:40:00');

INSERT INTO evaluations (evaluation_id, submission_id, run_number, relevance_score, completeness_score, conceptual_score, explanation_score, suggested_marks,
                         criterion_scores, correct_concepts, missing_concepts, mistakes, integrity_flags, model_name, status, evaluated_at) VALUES
 (1, 1, 1, 9.0, 7.0, 8.5, 8.0, 8.0,
  '[{"criterion": "Conceptual correctness", "marks": 3.5, "max": 4.0, "justification": "Correct definition of a stack and of the LIFO principle, expressed in the student''s own words."}, {"criterion": "Completeness", "marks": 2.0, "max": 3.0, "justification": "Covers push, pop, peek, isEmpty, array/linked-list implementation and two applications; isFull is not mentioned."}, {"criterion": "Clarity of explanation", "marks": 1.5, "max": 2.0, "justification": "Clear and well organised; the explanation of the top pointer could be more precise."}, {"criterion": "Relevance", "marks": 1.0, "max": 1.0, "justification": "The answer stays on the question."}]',
  '["stack is a linear data structure", "insertion and removal at the top only", "LIFO principle", "push, pop and peek operations", "array or linked-list implementation", "call stack and undo as applications"]',
  '["isFull operation", "expression evaluation / balanced parentheses"]',
  '[]', '[]', 'sample-data (not generated by an LLM)', 'success', '2026-11-22 11:00:00');

INSERT INTO feedback (feedback_id, evaluation_id, strengths, weaknesses, ai_feedback, improvement_suggestions, teacher_feedback) VALUES
 (1, 1, 'You defined the stack correctly, explained LIFO clearly and listed push, pop, peek and isEmpty.',
  'The answer does not mention isFull and gives only two applications.',
  'Good answer. You explained the LIFO principle and the main operations in your own words. To improve, also mention isFull and add an application such as balanced-parentheses checking.',
  '- Add the isFull operation and explain when it is used.
- Give one worked example, such as checking balanced parentheses with a stack.',
  'Good answer. You explained the LIFO principle and the main operations in your own words. To improve, mention isFull and add an example such as balanced-parentheses checking. I gave half a mark extra for the clear explanation.');

INSERT INTO marks (mark_id, submission_id, evaluation_id, approved_by, suggested_marks, final_marks, is_published, approved_at) VALUES
 (1, 1, 1, 1, 8.00, 8.50, 1, '2026-11-22 15:30:00');

INSERT INTO audit_logs (user_id, action, entity_type, entity_id, details, created_at) VALUES
 (1, 'sample_data_loaded', 'system', NULL, 'Demo records inserted by database.sql', '2026-11-20 09:00:00');
