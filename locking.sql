USE dbms_1;

-- =====================================================================
-- locking.sql: Concurrency Architecture & Locking Strategy Demonstration
-- A data-driven demonstration of Shared, Exclusive, Row, and Table locks
-- directly mapping to the AC-DBMS Locking Strategy Document.
-- =====================================================================

DROP TEMPORARY TABLE IF EXISTS demo_lock_reports;
DROP TEMPORARY TABLE IF EXISTS demo_lock_players;

-- 1. Create the heavily populated Player Data
CREATE TEMPORARY TABLE demo_lock_players (
    player_id INT PRIMARY KEY,
    player_name VARCHAR(50),
    rank_tier VARCHAR(50),
    behaviour_score INT,
    status VARCHAR(50)
);

CREATE TEMPORARY TABLE demo_lock_reports (
    report_id INT PRIMARY KEY AUTO_INCREMENT,
    player_id INT,
    report_details VARCHAR(255)
);

INSERT INTO demo_lock_players VALUES 
(1, 'Naruto', 'Diamond', 95, 'Legit'),
(2, 'Goku',   'Platinum', 80, 'Legit'),
(3, 'Luffy',  'Gold',     100,'Legit'),
(4, 'Zoro',   'Silver',   40, 'Under Review'),
(5, 'Sanji',  'Bronze',   75, 'Legit'),
(6, 'Vegeta', 'Master',   30, 'Under Review');

INSERT INTO demo_lock_reports (player_id, report_details) VALUES 
(4, 'Multiple speedhack reports submitted for Zoro in Sector 7'),
(6, 'Wallhack detected on Vegeta');

-- Print Initial State so you can prove what it looked like before locks
SELECT '======= STARTING DATABASE STATE =======' AS '';
SELECT * FROM demo_lock_players;


-- ---------------------------------------------------------
-- 1. SHARED LOCK (S-Lock)
-- ---------------------------------------------------------
SELECT '======= 1. SHARED LOCK =======' AS '';

START TRANSACTION;
    -- Penalty calculation engine dynamically reading historical reports
    SELECT count(*) AS total_historical_reports FROM demo_lock_reports WHERE player_id = 4 LOCK IN SHARE MODE;
    
    SELECT '--- Action: Acquired Shared Lock to read Zoros Reports securely ---' AS Status;
    SELECT * FROM demo_lock_reports WHERE player_id = 4;
COMMIT;


-- ---------------------------------------------------------
-- 2. EXCLUSIVE LOCK (X-Lock)
-- ---------------------------------------------------------
SELECT '======= 2. EXCLUSIVE LOCK =======' AS '';

START TRANSACTION;
    -- System is about to issue a ban, isolating the record completely
    SELECT * FROM demo_lock_players WHERE player_id = 4 FOR UPDATE;
    
    SELECT '--- Action: Acquired Exclusive Lock to physically process Ban safely ---' AS Status;
    
    -- Executing the ban safely
    UPDATE demo_lock_players SET status = 'Banned' WHERE player_id = 4;
    
    SELECT '--- Result: Write Operations Completed Inside the Lock Bubble ---' AS Status;
    SELECT player_name, behaviour_score, status FROM demo_lock_players WHERE player_id = 4;
COMMIT;


-- ---------------------------------------------------------
-- 3. ROW-LEVEL LOCK (Implicit Concurrency)
-- ---------------------------------------------------------
SELECT '======= 3. ROW-LEVEL LOCK =======' AS '';

START TRANSACTION;
    -- Processing a batch of cheat reports on different players in parallel
    UPDATE demo_lock_players SET behaviour_score = behaviour_score - 10 WHERE player_id = 6;
    UPDATE demo_lock_players SET behaviour_score = behaviour_score - 5 WHERE player_id = 5;
    
    SELECT '--- Action: Acquired specific Row-Level Locks natively using Update statements ---' AS Status;
    SELECT '--- Result: Scalable Concurrent Processing. Other players remain totally unlocked! ---' AS Status;
    SELECT player_name, behaviour_score, status FROM demo_lock_players WHERE player_id IN (5, 6);
COMMIT;


-- ---------------------------------------------------------
-- 4. TABLE-LEVEL LOCK
-- ---------------------------------------------------------
SELECT '======= 4. TABLE-LEVEL LOCK =======' AS '';

-- Mass global integrity audit. Recalculating all scores globally.
LOCK TABLES demo_lock_players WRITE;

    SELECT '--- Action: Entire Player Database array frozen for seasonal backup and global updates ---' AS Status;

    -- Adding +5 to all Legit players globally as a seasonal reward
    UPDATE demo_lock_players SET behaviour_score = behaviour_score + 5 WHERE status = 'Legit';
    
UNLOCK TABLES;

SELECT '--- Result: Global seasonal recalculation finished safely. Table Unlocked dynamically. ---' AS Status;


-- =====================================================================
-- FINAL PRESENTATION OUTPUT
-- =====================================================================

SELECT '==== FINAL DATABASE STATE (Proof of Modifications) ====' AS Output_Phase;
SELECT * FROM demo_lock_players;
