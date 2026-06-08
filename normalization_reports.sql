USE dbms_1;

-- =====================================================================
-- normalization_reports.sql
-- Direct 1NF to 5NF Journey (BCNF Omitted per request)
-- =====================================================================

DROP TABLE IF EXISTS norm_unf_reports;
CREATE TABLE norm_unf_reports (
    report_id         INT PRIMARY KEY,
    player_id         INT,
    player_name       VARCHAR(100),
    current_status    VARCHAR(100),
    reason_for_report VARCHAR(255)
);

INSERT INTO norm_unf_reports VALUES
(1, 1, 'Naruto', 'Legit Player', 'Normal Gameplay'),
(2, 2, 'Goku', 'Likely Hacker', 'Speedhack Detected'),
(3, 3, 'Luffy', 'Legit Player', 'Normal Gameplay'),
(4, 4, 'Ichigo', 'Legit Player', 'Normal Gameplay'),
(5, 5, 'Sasuke', 'Likely Hacker', 'Speedhack Detected'),
(6, 6, 'Zoro', 'Legit Player', 'Normal Gameplay'),
(7, 7, 'Vegeta', 'Likely Hacker', 'Speedhack Detected'),
(8, 8, 'Eren', 'High Risk (Under Review)', 'Fake Lag / Silent Aim'),
(9, 9, 'Gon', 'Legit Player', 'Normal Gameplay'),
(10, 10, 'Killua', 'High Risk (Under Review)', 'Fake Lag / Silent Aim');

SELECT '======= ORIGINAL REPORTS TABLE (UNF) =======' AS '';
SELECT * FROM norm_unf_reports;

-- =====================================================================
-- 1NF — First Normal Form
-- =====================================================================
-- Rule: Atomic values, no repeating groups.
-- Fix by splitting the values ('Fake Lag / Silent Aim') into multiple atomic rows.

DROP TABLE IF EXISTS norm_1nf_reports;
CREATE TABLE norm_1nf_reports (
    report_id         INT,
    player_id         INT,
    player_name       VARCHAR(100),
    current_status    VARCHAR(100),
    reason_for_report VARCHAR(255)
);

INSERT INTO norm_1nf_reports VALUES
(1, 1, 'Naruto', 'Legit Player', 'Normal Gameplay'),
(2, 2, 'Goku', 'Likely Hacker', 'Speedhack Detected'),
(3, 3, 'Luffy', 'Legit Player', 'Normal Gameplay'),
(4, 4, 'Ichigo', 'Legit Player', 'Normal Gameplay'),
(5, 5, 'Sasuke', 'Likely Hacker', 'Speedhack Detected'),
(6, 6, 'Zoro', 'Legit Player', 'Normal Gameplay'),
(7, 7, 'Vegeta', 'Likely Hacker', 'Speedhack Detected'),
(8, 8, 'Eren', 'High Risk (Under Review)', 'Fake Lag'),
(8, 8, 'Eren', 'High Risk (Under Review)', 'Silent Aim'),
(9, 9, 'Gon', 'Legit Player', 'Normal Gameplay'),
(10, 10, 'Killua', 'High Risk (Under Review)', 'Fake Lag'),
(10, 10, 'Killua', 'High Risk (Under Review)', 'Silent Aim');

SELECT '======= 1NF: Split multi-valued reasons into atomic rows =======' AS '';
SELECT '--- REPORTS (1NF) ---' AS '';
SELECT * FROM norm_1nf_reports;

-- =====================================================================
-- 2NF — Second Normal Form
-- =====================================================================
-- Rule: Must be in 1NF + no partial dependencies.
-- player_name depends only on player_id, not on the entire report metric.

DROP TABLE IF EXISTS norm_2nf_players;
CREATE TABLE norm_2nf_players AS
SELECT DISTINCT player_id, player_name FROM norm_1nf_reports;

DROP TABLE IF EXISTS norm_2nf_reports;
CREATE TABLE norm_2nf_reports AS
SELECT DISTINCT report_id, player_id, current_status, reason_for_report FROM norm_1nf_reports;

SELECT '======= 2NF: Extracted player_name to Players table =======' AS '';
SELECT '--- REPORTS (2NF) ---' AS '';
SELECT * FROM norm_2nf_reports;
SELECT '--- PLAYERS (2NF) ---' AS '';
SELECT * FROM norm_2nf_players;

-- =====================================================================
-- 3NF — Third Normal Form
-- =====================================================================
-- Rule: Must be in 2NF + no transitive dependencies.
-- Transitive Error: report_id -> player_id -> current_status.
-- Fix 1: Move current_status directly to the Players table.
-- Fix 2: Convert structural string enums into autonomous dictionaries to remove text anomalies.

-- Generating Independent Dictionaries
DROP TABLE IF EXISTS norm_3nf_playerstatuses;
CREATE TABLE norm_3nf_playerstatuses (
    status_id      INT PRIMARY KEY AUTO_INCREMENT,
    current_status VARCHAR(100)
);
INSERT INTO norm_3nf_playerstatuses (current_status) VALUES ('Legit Player'), ('Likely Hacker'), ('High Risk (Under Review)');

DROP TABLE IF EXISTS norm_3nf_reasons;
CREATE TABLE norm_3nf_reasons (
    reason_id         INT PRIMARY KEY AUTO_INCREMENT,
    reason_for_report VARCHAR(255)
);
INSERT INTO norm_3nf_reasons (reason_for_report) VALUES ('Normal Gameplay'), ('Speedhack Detected'), ('Fake Lag'), ('Silent Aim');

-- Applying Transitive Fix and Lookup Mapping
DROP TABLE IF EXISTS norm_3nf_players;
CREATE TABLE norm_3nf_players AS
SELECT DISTINCT p.player_id, p.player_name, ps.status_id 
FROM norm_2nf_players p
JOIN norm_2nf_reports r ON p.player_id = r.player_id
JOIN norm_3nf_playerstatuses ps ON r.current_status = ps.current_status;

DROP TABLE IF EXISTS norm_3nf_reports;
CREATE TABLE norm_3nf_reports AS
SELECT DISTINCT r.report_id, r.player_id, rr.reason_id 
FROM norm_2nf_reports r
JOIN norm_3nf_reasons rr ON r.reason_for_report = rr.reason_for_report;

SELECT '======= 3NF: Resolved Transitive Dependency & Mapped Dictionaries =======' AS '';
SELECT '--- REPORTS (3NF) ---' AS '';
SELECT * FROM norm_3nf_reports;
SELECT '--- PLAYERS (3NF) ---' AS '';
SELECT * FROM norm_3nf_players;
SELECT '--- REASONS (3NF - Dictionary) ---' AS '';
SELECT * FROM norm_3nf_reasons;
SELECT '--- STATUS (3NF - Dictionary) ---' AS '';
SELECT * FROM norm_3nf_playerstatuses;

-- =====================================================================
-- 4NF — Fourth Normal Form
-- =====================================================================
-- Rule: Must be in 3NF + no Multi-Valued Dependencies (MVDs).
-- FLAW: report_id ->-> reason_id (One report, multiple independent reasons) is an MVD.
-- FIX: We MUST isolate the Multi-Valued Dependency by splitting Reports into TWO tables natively.

DROP TABLE IF EXISTS norm_4nf_reports;
CREATE TABLE norm_4nf_reports AS
SELECT DISTINCT report_id, player_id FROM norm_3nf_reports;

DROP TABLE IF EXISTS norm_4nf_report_reasons;
CREATE TABLE norm_4nf_report_reasons AS
SELECT DISTINCT report_id, reason_id FROM norm_3nf_reports;

SELECT '======= 4NF: Split the Multi-Valued Dependency (report_id ->-> reason_id) =======' AS '';
SELECT '--- REPORTS (4NF) ---' AS '';
SELECT * FROM norm_4nf_reports;
SELECT '--- REPORT_REASONS (4NF) ---' AS '';
SELECT * FROM norm_4nf_report_reasons;
SELECT '--- PLAYERS (4NF - Unchanged) ---' AS '';
SELECT * FROM norm_3nf_players;
SELECT '--- REASONS (4NF - Unchanged) ---' AS '';
SELECT * FROM norm_3nf_reasons;
SELECT '--- STATUS (4NF - Unchanged) ---' AS '';
SELECT * FROM norm_3nf_playerstatuses;

-- =====================================================================
-- 5NF — Fifth Normal Form (Project-Join NF)
-- =====================================================================
-- Rule: Must be in 4NF + no hidden join dependencies (no Phantom Rows upon rejoining).
SELECT '======= 5NF: No structural change needed — The 5 pure tables satisfy 5NF natively =======' AS '';
SELECT '--- FINAL ARCHITECTURE (5NF) ---' AS '';
SELECT * FROM norm_4nf_reports;
SELECT * FROM norm_4nf_report_reasons;
SELECT * FROM norm_3nf_reasons;
SELECT * FROM norm_3nf_players;
SELECT * FROM norm_3nf_playerstatuses;