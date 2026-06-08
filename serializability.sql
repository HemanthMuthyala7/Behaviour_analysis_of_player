USE dbms_1;

-- =======================================================================
-- serializability.sql: Concurrency Control (Isolation Levels)
-- Demonstrating SERIALIZABILITY, the highest level of Transaction Isolation.
-- It strictly guarantees that concurrent transactions are executed as if 
-- they were running one after the other (sequentially), perfectly preventing
-- Dirty Reads, Non-Repeatable Reads, and Phantom Reads.
-- =======================================================================

DROP TEMPORARY TABLE IF EXISTS conc_players;

-- System Setup
CREATE TEMPORARY TABLE conc_players (
    player_id INT PRIMARY KEY,
    player_name VARCHAR(50),
    behaviour_score INT,
    status VARCHAR(50)
);

INSERT INTO conc_players VALUES 
(1, 'Naruto', 100, 'Legit'),
(2, 'Goku',   100, 'Legit');

SELECT '======= STARTING CONCURRENCY STATE =======' AS '';
SELECT * FROM conc_players;


SET SESSION TRANSACTION ISOLATION LEVEL SERIALIZABLE;

SELECT '======= STARTING STRICT SERIALIZABLE TRANSACTION =======' AS '';

START TRANSACTION;
    
    -- In Serializable mode, this pure SELECT automatically locks the row natively.
    -- If Admin B tries to update Naruto right now in another terminal, they are completely frozen until Admin A commits.
    SELECT behaviour_score FROM conc_players WHERE player_id = 1;
    
    SELECT '--- Action: Naruto''s record is read and implicitly locked against parallel writers due to Serializability ---' AS Status;

    -- Admin A makes the penalty update
    UPDATE conc_players SET behaviour_score = behaviour_score - 15, status = 'Warning' WHERE player_id = 1;
    
    SELECT '--- Result: The update is safely executed. Because of strictly sequential processing, no "Lost Updates" can occur. ---' AS Status;

COMMIT;

-- Revert back to standard MySQL default just for database health
SET SESSION TRANSACTION ISOLATION LEVEL REPEATABLE READ;

SELECT '======= FINAL DATABASE STATE =======' AS '';
SELECT * FROM conc_players WHERE player_id = 1;
