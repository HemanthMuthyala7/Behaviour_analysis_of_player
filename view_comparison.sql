USE dbms_1;

-- =========================================================
-- FINAL DATABASE SNAPSHOT (ALL TABLES)
-- =========================================================
SELECT '======= 1. PLAYERS =======' as '';
SELECT * FROM players;

SELECT '======= 2. GLOBAL BENCHMARKS =======' as '';
SELECT * FROM global_benchmark;

SELECT '======= 3. MATCHES =======' as '';
SELECT 
    m.match_id, 
    p.player_id AS 'Player ID',
    p.player_name AS 'Reported Player',
    m.match_type, 
    m.date_played 
FROM matches m
LEFT JOIN players p ON p.player_id = m.player_id;

SELECT '======= 4. BEHAVIOUR (RAW) =======' as '';
SELECT * FROM behaviour;

SELECT '======= 5. BEHAVIOUR REPORT (ANALYSIS) =======' as '';
SELECT * FROM behaviour_report;

SELECT '======= 6. REPORTS (FLAGS) =======' as '';
SELECT 
    r.report_id,
    p.player_name,
    m.match_type AS 'Reported In Match Type',
    r.status,
    r.reason
FROM reports r
LEFT JOIN players p ON p.player_id = r.player_id
LEFT JOIN matches m ON m.match_id = r.match_id;

SELECT '======= 7. REVIEWS (DECISIONS) =======' as '';
SELECT * FROM reviews;

SELECT '======= 8. PENALTIES (BANS) =======' as '';
SELECT * FROM penalty;
