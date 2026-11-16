-- Teman Kelompok - skema database (MySQL 8 / MariaDB)
-- Dijalankan otomatis oleh Docker saat database pertama kali dibuat,
-- atau impor manual lewat phpMyAdmin.
SET NAMES utf8mb4;

CREATE TABLE IF NOT EXISTS users (
  id INT AUTO_INCREMENT PRIMARY KEY,
  role VARCHAR(10) NOT NULL,
  name VARCHAR(120) NOT NULL,
  email VARCHAR(160) NOT NULL UNIQUE,
  nim VARCHAR(30) NOT NULL DEFAULT '',
  password_hash VARCHAR(255) NOT NULL,
  lecturer_code VARCHAR(20) NULL UNIQUE,
  token VARCHAR(64) NULL,
  token_expires BIGINT NULL,
  failed_logins INT NOT NULL DEFAULT 0,
  lock_until BIGINT NULL,
  reset_requested_at BIGINT NULL,
  avatar MEDIUMTEXT NULL,
  avatar_v BIGINT NULL,
  recovery_hash VARCHAR(255) NULL,
  created_at BIGINT NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS courses (
  id INT AUTO_INCREMENT PRIMARY KEY,
  owner_id INT NOT NULL,
  name VARCHAR(160) NOT NULL,
  code VARCHAR(20) NULL UNIQUE,
  created_at BIGINT NOT NULL,
  FOREIGN KEY (owner_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS enrollments (
  user_id INT NOT NULL,
  course_id INT NOT NULL,
  created_at BIGINT NOT NULL,
  PRIMARY KEY (user_id, course_id),
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
  FOREIGN KEY (course_id) REFERENCES courses(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS tasks (
  id INT AUTO_INCREMENT PRIMARY KEY,
  course_id INT NOT NULL,
  title VARCHAR(200) NOT NULL,
  deadline DATETIME NOT NULL,
  note TEXT NULL,
  draw_id INT NULL,
  created_at BIGINT NOT NULL,
  FOREIGN KEY (course_id) REFERENCES courses(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS task_groups (
  task_id INT NOT NULL,
  idx INT NOT NULL,
  name VARCHAR(60) NOT NULL,
  size INT NOT NULL DEFAULT 0,
  accepted TINYINT NOT NULL DEFAULT 0,
  accepted_at BIGINT NULL,
  PRIMARY KEY (task_id, idx),
  FOREIGN KEY (task_id) REFERENCES tasks(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS draws (
  id INT AUTO_INCREMENT PRIMARY KEY,
  course_id INT NOT NULL,
  gacha TINYINT NOT NULL DEFAULT 1,
  group_count INT NOT NULL DEFAULT 0,
  student_count INT NOT NULL DEFAULT 0,
  session_id INT NULL,
  locked TINYINT NOT NULL DEFAULT 0,
  created_at BIGINT NOT NULL,
  FOREIGN KEY (course_id) REFERENCES courses(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS draw_members (
  draw_id INT NOT NULL,
  idx INT NOT NULL,
  name VARCHAR(60) NOT NULL,
  user_id INT NOT NULL,
  PRIMARY KEY (draw_id, user_id),
  FOREIGN KEY (draw_id) REFERENCES draws(id) ON DELETE CASCADE,
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS join_sessions (
  id INT AUTO_INCREMENT PRIMARY KEY,
  course_id INT NOT NULL,
  pin VARCHAR(6) NOT NULL,
  capacity INT NOT NULL,
  group_count INT NOT NULL,
  ends_at BIGINT NOT NULL,
  created_at BIGINT NOT NULL,
  FOREIGN KEY (course_id) REFERENCES courses(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS session_members (
  session_id INT NOT NULL,
  user_id INT NOT NULL,
  idx INT NOT NULL,
  joined_at BIGINT NOT NULL,
  PRIMARY KEY (session_id, user_id),
  FOREIGN KEY (session_id) REFERENCES join_sessions(id) ON DELETE CASCADE,
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS session_verified (
  session_id INT NOT NULL,
  user_id INT NOT NULL,
  PRIMARY KEY (session_id, user_id),
  FOREIGN KEY (session_id) REFERENCES join_sessions(id) ON DELETE CASCADE,
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS group_links (
  course_id INT NOT NULL,
  group_name VARCHAR(60) NOT NULL,
  link VARCHAR(400) NOT NULL,
  PRIMARY KEY (course_id, group_name),
  FOREIGN KEY (course_id) REFERENCES courses(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS notifications (
  id INT AUTO_INCREMENT PRIMARY KEY,
  user_id INT NOT NULL,
  tone VARCHAR(10) NOT NULL,
  tag VARCHAR(40) NOT NULL,
  title VARCHAR(200) NOT NULL,
  subtitle VARCHAR(300) NOT NULL,
  created_at BIGINT NOT NULL,
  is_read TINYINT NOT NULL DEFAULT 0,
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS attendance (
  course_id INT NOT NULL,
  user_id INT NOT NULL,
  day VARCHAR(10) NOT NULL,
  status VARCHAR(10) NOT NULL,
  PRIMARY KEY (course_id, user_id, day),
  FOREIGN KEY (course_id) REFERENCES courses(id) ON DELETE CASCADE,
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS group_meta (
  draw_id INT NOT NULL,
  idx INT NOT NULL,
  title VARCHAR(60) NULL,
  leader_nim VARCHAR(30) NULL,
  PRIMARY KEY (draw_id, idx),
  FOREIGN KEY (draw_id) REFERENCES draws(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS sessions (
  token_hash CHAR(64) NOT NULL PRIMARY KEY,
  user_id INT NOT NULL,
  device VARCHAR(80) NULL,
  created_at BIGINT NOT NULL,
  expires_at BIGINT NOT NULL,
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS login_attempts (
  k VARCHAR(64) NOT NULL PRIMARY KEY,
  fails INT NOT NULL DEFAULT 0,
  lock_until BIGINT NULL,
  updated_at BIGINT NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
