USE dbms_1;

-- 1. Players Table
SELECT '======= 1. PLAYERS TABLE =======' AS '';
SELECT * FROM players;

-- 1B. Player Statistics
SELECT '======= 1B. PLAYER STATISTICS =======' AS '';
SELECT COUNT(*) AS 'Total Players',
       ROUND(AVG(level), 1) AS 'Average Player Level'
FROM players;

SELECT rank_tier AS 'Rank Tier', COUNT(*) AS 'Player Count'
FROM players
GROUP BY rank_tier
ORDER BY 'Player Count' DESC;

-- 2. Global Benchmarks
SELECT '======= 2. GLOBAL BENCHMARKS =======' AS '';
SELECT * FROM global_benchmark;

-- 3. Matches Table
SELECT '======= 3. MATCHES TABLE =======' AS '';
SELECT 
    m.match_id,
    m.match_type,
    gb.expected_kills AS 'Benchmark Target',
    m.date_played
FROM matches m
JOIN global_benchmark gb ON m.match_type = gb.match_type;

-- 4. Raw Behaviour Input
SELECT '======= 4. RAW BEHAVIOUR INPUT =======' AS '';
SELECT * FROM behaviour;

-- 5A. Behaviour Analysis
SELECT '======= 5A. BEHAVIOUR ANALYSIS =======' AS '';
SELECT 
    p.player_name,
    m.match_type,
    CONCAT(b.kills, ' (Exp: ', gb.expected_kills, ')') AS 'Kills',
    CONCAT(b.headshots, ' (', ROUND((b.headshots/b.kills)*100, 2), '%)') AS 'Headshots',
    CONCAT(b.speed, ' (Max: ', gb.max_speed_allowed, ')') AS 'Speed',
    b.reaction_time AS 'Reaction(ms)',
    b.ping AS 'Ping',
    b.accuracy AS 'Accuracy %',
    br.behaviour_score AS 'Score',
    br.classification AS 'Verdict'
FROM behaviour_report br
JOIN behaviour b ON b.player_id = br.player_id AND b.match_id = br.match_id
JOIN players p ON p.player_id = br.player_id
JOIN matches m ON m.match_id = br.match_id
JOIN global_benchmark gb ON gb.match_type = m.match_type;

-- 5B. Score Breakdown
SELECT '======= 5B. SCORE BREAKDOWN =======' AS '';
SELECT 
    p.player_name,
    br.kill_score AS 'Kill Scr',
    br.headshot_score AS 'HS Scr',
    br.speed_score AS 'Spd Scr',
    br.reaction_score AS 'React Scr',
    br.ping_score AS 'Ping Scr',
    br.behaviour_score AS 'Final Score'
FROM behaviour_report br
JOIN players p ON p.player_id = br.player_id;

-- 6. Live Risk Snapshot
SELECT '======= 6. LIVE RISK SNAPSHOT (CalculateRiskRating) =======' AS '';
SELECT 
    player_id,
    player_name, 
    status AS 'Current Status',
    CalculateRiskRating(player_id) AS 'Live Risk Rating'
FROM players;

-- 6.1 Function Exception Demo
SELECT '======= 6.1 RISK CALCULATION ERROR (No Behaviour Data) =======' AS '';
SELECT CalculateRiskRating(11) AS 'Result for Sanji [ID 11] (No Behaviour Data)';

-- 7. Reports Table
SELECT '======= 7. REPORTS TABLE =======' AS '';
SELECT 
    r.report_id,
    r.player_id, 
    p.player_name,
    r.status AS 'Current Status',
    r.reason AS 'Reason for Report'
FROM reports r
JOIN players p ON p.player_id = r.player_id;

-- 7B. SET: High Risk Union Likely Hacker
SELECT '======= 7B. SET: HIGH RISK UNION LIKELY HACKER =======' AS '';
SELECT p.player_name, r.status, r.reason, 'First Pass Flag' AS source
FROM reports r
JOIN players p ON p.player_id = r.player_id 
WHERE r.status = 'High Risk (Under Review)'
UNION
SELECT p.player_name, r.status, r.reason, 'Final Verdict' AS source
FROM reports r
JOIN players p ON p.player_id = r.player_id 
WHERE r.status = 'Likely Hacker';

-- 8. Reviews Table
SELECT '======= 8. REVIEWS TABLE =======' AS '';
SELECT 
    r.review_id,
    p.player_name,
    r.behaviour_score,
    r.verdict,
    r.times_reported AS 'Times Reported'
FROM reviews r
JOIN players p ON p.player_id = r.player_id;

-- 9. Penalty Report
SELECT '======= 9. PENALTY REPORT =======' AS '';
SELECT 
    p.player_name,
    pn.final_status AS 'Status',
    pn.behaviour_score AS 'Score',
    pn.punishment AS 'Action Taken',
    pn.penalty_date AS 'Date'
FROM penalty pn
JOIN players p ON p.player_id = pn.player_id;

-- 9C. Penalty Statistics
SELECT '======= 9C. PENALTY STATISTICS =======' AS '';
SELECT COUNT(*) AS 'Total Penalties Issued' FROM penalty;

SELECT 
    punishment AS 'Penalty Type',
    COUNT(*) AS 'Count',
    ROUND(AVG(behaviour_score), 2) AS 'Avg Score'
FROM penalty
GROUP BY punishment;

-- 9B. SUBQUERY: PLAYERS IN PENALTY LOG
SELECT '======= 9B. PENALIZED PLAYER DETAILS =======' AS '';
SELECT player_id, player_name, status, rank_tier 
FROM players 
WHERE player_id IN (SELECT player_id FROM penalty);

-- 10. Manual Admin Review
SELECT '======= 10. MANUAL ADMIN REVIEW (P ReviewPlayerStatus on Player 5: Sasuke) =======' AS '';
CALL ReviewPlayerStatus(5, @msg);
SELECT @msg AS 'Procedure Output';

-- 10.1 Procedure Exception Demo
SELECT '======= 10.1 MANUAL REVIEW ERROR (Player Not Found) =======' AS '';
CALL ReviewPlayerStatus(12, @msg2);
SELECT @msg2 AS 'System Error Caught (Searching for missing player Ragna)';

-- 11. Comprehensive View
SELECT '======= 11. MASTER SCORECARD =======' AS '';
CREATE OR REPLACE VIEW vw_comprehensive_analysis AS
SELECT 
    p.player_name,
    m.match_type,
    br.behaviour_score AS score,
    br.classification AS verdict,
    b.ping,
    b.accuracy
FROM behaviour_report br
JOIN behaviour b ON b.player_id = br.player_id AND b.match_id = br.match_id
JOIN players p ON p.player_id = br.player_id
JOIN matches m ON m.match_id = br.match_id;

SELECT * FROM vw_comprehensive_analysis;

-- 12. Cursor audit report
SELECT '======= 12. PENALTY AUDIT REPORT =======' AS '';
CALL GeneratePenaltyAuditReport();
