-- ================================================================
-- SANSKRUTAM WOMEN'S HOSPITAL — DATABASE SCHEMA
-- Compatible with MySQL 8.0+ / MariaDB 10.5+
-- ================================================================

-- Create & use database
CREATE DATABASE IF NOT EXISTS sanskrutam_hospital
  CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE sanskrutam_hospital;

-- ================================================================
-- TABLE: admin_users
-- ================================================================
CREATE TABLE IF NOT EXISTS admin_users (
  id          INT AUTO_INCREMENT PRIMARY KEY,
  username    VARCHAR(50) UNIQUE NOT NULL,
  password    VARCHAR(255) NOT NULL,   -- store bcrypt hash ONLY
  full_name   VARCHAR(100),
  email       VARCHAR(120),
  is_active   TINYINT(1) DEFAULT 1,
  created_at  DATETIME DEFAULT CURRENT_TIMESTAMP,
  last_login  DATETIME
);

-- Seed admin (password = 'admin123', bcrypt hash)
INSERT INTO admin_users (username, password, full_name)
VALUES ('admin', '$2b$12$exampleHashHere_replace_with_real_bcrypt', 'Hospital Admin')
ON DUPLICATE KEY UPDATE username = username;

-- ================================================================
-- TABLE: doctors
-- ================================================================
CREATE TABLE IF NOT EXISTS doctors (
  id              INT AUTO_INCREMENT PRIMARY KEY,
  slug            VARCHAR(50) UNIQUE NOT NULL,  -- e.g. 'dr-axay'
  full_name       VARCHAR(100) NOT NULL,
  specialization  VARCHAR(255),
  available_days  VARCHAR(100) DEFAULT 'Mon-Sat',
  morning_start   TIME DEFAULT '10:00:00',
  morning_end     TIME DEFAULT '13:00:00',
  evening_start   TIME DEFAULT '17:00:00',
  evening_end     TIME DEFAULT '20:00:00',
  slot_duration   INT DEFAULT 30,   -- minutes
  is_active       TINYINT(1) DEFAULT 1,
  created_at      DATETIME DEFAULT CURRENT_TIMESTAMP
);

INSERT INTO doctors (slug, full_name, specialization, available_days) VALUES
  ('dr-axay',   'Dr. Axay B. Jajadiya',   'Obstetrics & Gynaecology · Adv. Laparoscopic Surgeon', 'Mon-Sat'),
  ('dr-snehal', 'Dr. Snehal A. Jajadiya', 'Garbhvigyan Specialist · Garbhasanskar Trainer',        'Mon-Sat')
ON DUPLICATE KEY UPDATE slug = slug;

-- ================================================================
-- TABLE: patients
-- ================================================================
CREATE TABLE IF NOT EXISTS patients (
  id           INT AUTO_INCREMENT PRIMARY KEY,
  first_name   VARCHAR(80) NOT NULL,
  last_name    VARCHAR(80),
  phone        VARCHAR(20) NOT NULL,
  email        VARCHAR(120),
  age          TINYINT UNSIGNED,
  address      TEXT,
  notes        TEXT,
  created_at   DATETIME DEFAULT CURRENT_TIMESTAMP,
  updated_at   DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  UNIQUE KEY uq_phone (phone)
);

-- ================================================================
-- TABLE: appointments
-- ================================================================
CREATE TABLE IF NOT EXISTS appointments (
  id             BIGINT AUTO_INCREMENT PRIMARY KEY,
  patient_id     INT NOT NULL,
  doctor_id      INT NOT NULL,
  service        VARCHAR(120),
  appt_date      DATE NOT NULL,
  appt_slot      TIME NOT NULL,         -- e.g. '10:00:00'
  status         ENUM('pending','confirmed','completed','rejected','cancelled') DEFAULT 'pending',
  booked_via     ENUM('website','whatsapp','phone','walk-in') DEFAULT 'website',
  admin_notes    TEXT,
  notified       TINYINT(1) DEFAULT 0,
  created_at     DATETIME DEFAULT CURRENT_TIMESTAMP,
  updated_at     DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

  CONSTRAINT fk_appt_patient FOREIGN KEY (patient_id) REFERENCES patients(id) ON DELETE CASCADE,
  CONSTRAINT fk_appt_doctor  FOREIGN KEY (doctor_id)  REFERENCES doctors(id)  ON DELETE RESTRICT,

  -- Prevent double-booking: same doctor, same date, same slot
  UNIQUE KEY uq_slot_lock (doctor_id, appt_date, appt_slot)
);

-- ================================================================
-- TABLE: blocked_slots  (for holidays, leaves, etc.)
-- ================================================================
CREATE TABLE IF NOT EXISTS blocked_slots (
  id          INT AUTO_INCREMENT PRIMARY KEY,
  doctor_id   INT NOT NULL,
  block_date  DATE NOT NULL,
  block_slot  TIME,           -- NULL = entire day blocked
  reason      VARCHAR(255),
  created_at  DATETIME DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_block_doctor FOREIGN KEY (doctor_id) REFERENCES doctors(id) ON DELETE CASCADE
);

-- ================================================================
-- INDEXES for fast queries
-- ================================================================
CREATE INDEX idx_appt_date       ON appointments(appt_date);
CREATE INDEX idx_appt_status     ON appointments(status);
CREATE INDEX idx_appt_doctor     ON appointments(doctor_id);
CREATE INDEX idx_appt_patient    ON appointments(patient_id);
CREATE INDEX idx_patient_phone   ON patients(phone);

-- ================================================================
-- USEFUL VIEWS
-- ================================================================

-- Full appointment details view
CREATE OR REPLACE VIEW v_appointments AS
SELECT
  a.id,
  CONCAT(p.first_name, ' ', IFNULL(p.last_name,'')) AS patient_name,
  p.phone,
  d.full_name   AS doctor_name,
  d.slug        AS doctor_slug,
  a.service,
  a.appt_date,
  TIME_FORMAT(a.appt_slot,'%h:%i %p') AS slot_label,
  a.status,
  a.booked_via,
  a.created_at
FROM appointments a
JOIN patients p ON p.id = a.patient_id
JOIN doctors  d ON d.id = a.doctor_id;

-- Today's appointments
CREATE OR REPLACE VIEW v_today_appointments AS
SELECT * FROM v_appointments WHERE appt_date = CURDATE();

-- Available slot checker (returns booked slots for a doctor+date)
-- Usage: SELECT appt_slot FROM appointments WHERE doctor_id=? AND appt_date=? AND status NOT IN ('rejected','cancelled');

-- ================================================================
-- STORED PROCEDURE: Book appointment safely
-- ================================================================
DELIMITER //
CREATE PROCEDURE sp_book_appointment(
  IN p_first_name  VARCHAR(80),
  IN p_last_name   VARCHAR(80),
  IN p_phone       VARCHAR(20),
  IN p_doctor_slug VARCHAR(50),
  IN p_service     VARCHAR(120),
  IN p_date        DATE,
  IN p_slot        TIME,
  OUT p_result     VARCHAR(50)
)
BEGIN
  DECLARE v_patient_id INT;
  DECLARE v_doctor_id  INT;

  -- Prevent SQL injection via strict types (parameterised call)
  -- Validate doctor
  SELECT id INTO v_doctor_id FROM doctors WHERE slug = p_doctor_slug AND is_active = 1 LIMIT 1;
  IF v_doctor_id IS NULL THEN
    SET p_result = 'ERROR_INVALID_DOCTOR'; LEAVE sp_book_appointment; END IF;

  -- Upsert patient
  INSERT INTO patients (first_name, last_name, phone)
  VALUES (p_first_name, p_last_name, p_phone)
  ON DUPLICATE KEY UPDATE first_name = p_first_name, last_name = p_last_name;
  SELECT id INTO v_patient_id FROM patients WHERE phone = p_phone LIMIT 1;

  -- Check blocked slot
  IF EXISTS (SELECT 1 FROM blocked_slots WHERE doctor_id=v_doctor_id AND block_date=p_date AND (block_slot=p_slot OR block_slot IS NULL)) THEN
    SET p_result = 'ERROR_SLOT_BLOCKED'; LEAVE sp_book_appointment; END IF;

  -- Insert appointment (UNIQUE constraint prevents double-booking)
  INSERT INTO appointments (patient_id, doctor_id, service, appt_date, appt_slot)
  VALUES (v_patient_id, v_doctor_id, p_service, p_date, p_slot);

  SET p_result = CONCAT('SUCCESS:', LAST_INSERT_ID());
END //
DELIMITER ;

-- ================================================================
-- SAMPLE DATA (remove in production)
-- ================================================================
INSERT INTO patients (first_name, last_name, phone) VALUES
  ('Priya',   'Shah',   '9876543210'),
  ('Meera',   'Patel',  '9898989898'),
  ('Kavita',  'Desai',  '9123456789');

INSERT INTO appointments (patient_id, doctor_id, service, appt_date, appt_slot, status, booked_via) VALUES
  (1, 1, 'Antenatal / Maternity Checkup',        CURDATE(), '10:00:00', 'confirmed', 'website'),
  (2, 1, 'Gynaecology Consultation',              CURDATE(), '10:30:00', 'pending',   'whatsapp'),
  (3, 2, 'Garbh Sanskar Session',                 CURDATE(), '17:00:00', 'confirmed', 'website');

-- ================================================================
-- END OF SCHEMA
-- ================================================================
