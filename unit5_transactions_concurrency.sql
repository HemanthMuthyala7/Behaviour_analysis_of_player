USE dbms_1;

DROP TEMPORARY TABLE IF EXISTS demo_penalties;
DROP TEMPORARY TABLE IF EXISTS demo_reports;
DROP TEMPORARY TABLE IF EXISTS demo_players;

CREATE TEMPORARY TABLE demo_players (
    player_id INT PRIMARY KEY,
    player_name VARCHAR(50),
    rank_tier VARCHAR(50),
    behaviour_score INT,
    status VARCHAR(50)
);

CREATE TEMPORARY TABLE demo_reports (
    report_id INT PRIMARY KEY,
    player_id INT,
    hack_suspected VARCHAR(100),
    report_status VARCHAR(50)
);

CREATE TEMPORARY TABLE demo_penalties (
    penalty_id INT PRIMARY KEY AUTO_INCREMENT,
    player_id INT,
    punishment VARCHAR(100)
);

INSERT INTO demo_players VALUES 
(1, 'Naruto', 'Diamond', 95, 'Legit'),
(2, 'Goku',   'Platinum', 80, 'Legit'),
(3, 'Luffy',  'Gold',     100,'Legit'),
(4, 'Zoro',   'Silver',   40, 'Under Review');

INSERT INTO demo_reports VALUES 
(101, 2, 'Aimbot', 'Open'),
(102, 4, 'Speedhack', 'Open');


-- ==========================================
-- TRANSACTION 1
-- ==========================================
SELECT '======= TRANSACTION-1 =======' AS '';

START TRANSACTION;
    UPDATE demo_players SET status = 'Banned', behaviour_score = 0 WHERE player_id = 4;
    UPDATE demo_reports SET report_status = 'Closed' WHERE report_id = 102;
    INSERT INTO demo_penalties (player_id, punishment) VALUES (4, 'Permanent Ban');
COMMIT;

SELECT * FROM demo_players WHERE player_id = 4;
SELECT * FROM demo_penalties WHERE player_id = 4;


-- ==========================================
-- TRANSACTION 2
-- ==========================================
SELECT '======= TRANSACTION-2 =======' AS '';

START TRANSACTION;
    UPDATE demo_players SET status = 'Banned' WHERE player_id = 3;
    INSERT INTO demo_penalties (player_id, punishment) VALUES (3, 'False IP Ban');
ROLLBACK;

SELECT * FROM demo_players WHERE player_id = 3;


-- ==========================================
-- TRANSACTION 3
-- ==========================================
SELECT '======= TRANSACTION-3 =======' AS '';

START TRANSACTION;
    UPDATE demo_reports SET report_status = 'Closed - False Alarm' WHERE report_id = 101;
    SAVEPOINT after_report_closed;
    
    INSERT INTO demo_penalties (player_id, punishment) VALUES (2, 'Accidental Mute');
    UPDATE demo_players SET status = 'Restricted' WHERE player_id = 2;
    
    ROLLBACK TO SAVEPOINT after_report_closed;
COMMIT;

SELECT * FROM demo_reports WHERE player_id = 2;
SELECT * FROM demo_players WHERE player_id = 2;


-- ==========================================
-- TRANSACTION 4
-- ==========================================
SELECT '======= TRANSACTION-4 =======' AS '';

START TRANSACTION;
    UPDATE demo_players SET behaviour_score = behaviour_score + 5 WHERE player_id = 1;
    SAVEPOINT reward_naruto;
    
    UPDATE demo_players SET behaviour_score = behaviour_score + 5 WHERE player_id = 3;
    SAVEPOINT reward_luffy;
COMMIT;

SELECT player_name, behaviour_score FROM demo_players WHERE player_id IN (1, 3);


-- ==========================================
-- TRANSACTION 5
-- ==========================================
SELECT '======= TRANSACTION-5 =======' AS '';

START TRANSACTION;
    SAVEPOINT safety_checkpoint;
    UPDATE demo_players SET rank_tier = 'Elite Rating', behaviour_score = 100 WHERE player_id = 1;
    RELEASE SAVEPOINT safety_checkpoint;
COMMIT;

SELECT player_name, rank_tier, behaviour_score FROM demo_players WHERE player_id = 1;
