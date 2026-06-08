DROP DATABASE IF EXISTS dbms_1;
CREATE DATABASE dbms_1;
USE dbms_1;

-- 1. Players Table
CREATE TABLE players (
    player_id INT PRIMARY KEY AUTO_INCREMENT,
    player_name VARCHAR(100) NOT NULL,
    rank_tier VARCHAR(50),
    level INT,
    account_created_date DATE,
    status VARCHAR(50) DEFAULT 'Legit' 
);

-- 2. Global Benchmark Table (Standards) - Moved before Matches for FK
CREATE TABLE global_benchmark (
    benchmark_id INT PRIMARY KEY AUTO_INCREMENT,
    match_type VARCHAR(50) UNIQUE, -- Added UNIQUE for FK reference
    expected_kills INT,
    max_speed_allowed DECIMAL(10, 2),
    avg_reaction_time DECIMAL(10, 2),
    max_headshot_pct DECIMAL(10, 2) 
);

-- 3. Matches Table
CREATE TABLE matches (
    match_id INT PRIMARY KEY AUTO_INCREMENT,
    match_type VARCHAR(50), 
    date_played DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (match_type) REFERENCES global_benchmark(match_type) -- Link to Benchmark
);

-- 4. Reports Table (Initial Flagging)
CREATE TABLE reports (
    report_id INT PRIMARY KEY AUTO_INCREMENT,
    match_id INT,
    player_id INT,
    status VARCHAR(50) DEFAULT 'Suspected',
    reason VARCHAR(255), 
    FOREIGN KEY (match_id) REFERENCES matches(match_id),
    FOREIGN KEY (player_id) REFERENCES players(player_id)
);

-- 5. Behaviour Table (Input Data)
CREATE TABLE behaviour (
    behaviour_id INT PRIMARY KEY AUTO_INCREMENT,
    player_id INT,
    match_id INT,
    kills INT,
    headshots INT,
    speed DECIMAL(10, 2),
    reaction_time DECIMAL(10, 2),
    ping INT,
    accuracy DECIMAL(10, 2), -- Added to match seed.sql
    FOREIGN KEY (player_id) REFERENCES players(player_id),
    FOREIGN KEY (match_id) REFERENCES matches(match_id)
);

-- 6. Behaviour Report Table (Calculated Metrics)
CREATE TABLE behaviour_report (
    b_report_id INT PRIMARY KEY AUTO_INCREMENT,
    player_id INT,
    match_id INT,
    kill_score INT,
    headshot_score INT,
    speed_score INT,
    reaction_score INT,
    ping_score INT,
    behaviour_score DECIMAL(10,2),
    classification VARCHAR(100),
    FOREIGN KEY (player_id) REFERENCES players(player_id),
    FOREIGN KEY (match_id) REFERENCES matches(match_id)
);



-- 8. Reviews Table (Final Verdict)
CREATE TABLE reviews (
    review_id INT PRIMARY KEY AUTO_INCREMENT,
    player_id INT,
    match_id INT,
    behaviour_score DECIMAL(10, 2),
    verdict VARCHAR(100), -- Legit Player, Hacker, etc.
    times_reported INT,
    FOREIGN KEY (match_id) REFERENCES matches(match_id)
);

-- 9. Penalty Table (Final Enforcement)
CREATE TABLE penalty (
    p_id INT PRIMARY KEY AUTO_INCREMENT,
    player_id INT,
    player_name VARCHAR(100), -- Snapshot for reporting
    final_status VARCHAR(100), -- Derived from review
    behaviour_score DECIMAL(10, 2),
    punishment VARCHAR(100), -- Warning, Ban, etc.
    penalty_date DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (player_id) REFERENCES players(player_id)
);

-- Trigger to Automate Calculations
DELIMITER //

CREATE TRIGGER after_behaviour_insert
AFTER INSERT ON behaviour
FOR EACH ROW
BEGIN
    -- Variables for calculations
    DECLARE v_expected_kills INT;
    DECLARE v_max_speed DECIMAL(10,2);
    DECLARE v_avg_reaction DECIMAL(10,2);
    DECLARE v_max_headshot_pct DECIMAL(10,2);
    
    DECLARE v_kill_ratio DECIMAL(10,2);
    DECLARE v_headshot_pct DECIMAL(10,2);
    DECLARE v_speed_ratio DECIMAL(10,2);
    
    DECLARE v_kill_score INT DEFAULT 0;
    DECLARE v_headshot_score INT DEFAULT 0;
    DECLARE v_speed_score INT DEFAULT 0;
    DECLARE v_reaction_score INT DEFAULT 0;
    DECLARE v_ping_score INT DEFAULT 0;
    
    DECLARE v_final_score DECIMAL(10,2);
    DECLARE v_verdict VARCHAR(100);
    DECLARE v_status VARCHAR(50);
    DECLARE v_classification VARCHAR(100); -- Added missing declaration
    DECLARE v_accuracy DECIMAL(10,2); -- Added missing declaration
    DECLARE v_reason VARCHAR(255) DEFAULT 'None';
    DECLARE v_times_reported INT DEFAULT 0;
    DECLARE v_player_name VARCHAR(100); -- Added for penalty
    DECLARE v_punishment VARCHAR(100); -- Added for penalty

    -- 1. Get Benchmarks for this match type
    SELECT expected_kills, max_speed_allowed, avg_reaction_time, max_headshot_pct
    INTO v_expected_kills, v_max_speed, v_avg_reaction, v_max_headshot_pct
    FROM global_benchmark gb
    JOIN matches m ON m.match_type = gb.match_type
    WHERE m.match_id = NEW.match_id;

    -- Handle missing benchmark (fallback to avoid null errors)
    IF v_expected_kills IS NULL THEN SET v_expected_kills = 1; END IF;
    IF v_max_speed IS NULL THEN SET v_max_speed = 1; END IF;
    IF v_avg_reaction IS NULL THEN SET v_avg_reaction = 1; END IF;
    IF v_max_headshot_pct IS NULL THEN SET v_max_headshot_pct = 100; END IF; -- Default if not set
    
    -- 2. Calculate Ratios
    SET v_kill_ratio = NEW.kills / v_expected_kills;
    SET v_accuracy = NEW.accuracy; -- Set from input
    
    IF NEW.kills > 0 THEN
        SET v_headshot_pct = (NEW.headshots / NEW.kills) * 100;
    ELSE
        SET v_headshot_pct = 0;
    END IF;

    SET v_speed_ratio = NEW.speed / v_max_speed;

    -- 3. Calculate Scores (0 = Legit, 100 = Hacker)

    -- Kill Score
    IF v_kill_ratio <= 1.0 THEN SET v_kill_score = 0;
    ELSEIF v_kill_ratio <= 1.5 THEN SET v_kill_score = 20;
    ELSEIF v_kill_ratio <= 2.5 THEN SET v_kill_score = 50;
    ELSEIF v_kill_ratio <= 3.0 THEN SET v_kill_score = 80;
    ELSE SET v_kill_score = 100;
    END IF;

    -- Headshot Score
    IF v_headshot_pct <= 40 THEN SET v_headshot_score = 0;
    ELSEIF v_headshot_pct <= 55 THEN SET v_headshot_score = 40;
    ELSEIF v_headshot_pct <= 70 THEN SET v_headshot_score = 70;
    ELSE SET v_headshot_score = 100;
    END IF;

    -- Speed Score
    IF v_speed_ratio <= 1.0 THEN SET v_speed_score = 0;
    ELSEIF v_speed_ratio <= 1.1 THEN SET v_speed_score = 50;
    ELSE SET v_speed_score = 100;
    END IF;

    -- Reaction Score (Lower is simpler/suspicious if too low)
    IF NEW.reaction_time >= v_avg_reaction THEN SET v_reaction_score = 0; -- Normal
    ELSEIF NEW.reaction_time >= (v_avg_reaction * 0.8) THEN SET v_reaction_score = 40; -- Fast
    ELSEIF NEW.reaction_time >= (v_avg_reaction * 0.6) THEN SET v_reaction_score = 70; -- Very Fast
    ELSE SET v_reaction_score = 100; -- Inhuman
    END IF;

    -- Ping Score (High ping + good performance = suspicious lag switch)
    IF NEW.ping <= 60 THEN SET v_ping_score = 0;
    ELSEIF NEW.ping <= 100 THEN SET v_ping_score = 30;
    ELSE SET v_ping_score = 60;
    END IF;

    -- 4. Weighted Final Score Formula
    SET v_final_score = (v_kill_score * 0.25) + 
                        (v_headshot_score * 0.25) + 
                        (v_reaction_score * 0.20) + 
                        (v_speed_score * 0.20) + 
                        (v_ping_score * 0.10);

    -- Suspicion Check (Ping > 80ms AND Accuracy > 35%)
    -- Using the DIRECT input accuracy from the new table column
    IF NEW.ping > 80 AND NEW.accuracy > 35 THEN
        -- Boost score if laggy but accurate
        IF v_final_score < 60 THEN
            SET v_final_score = 60; 
            SET v_reason = 'Lag Switch Suspicion';
        END IF;
    END IF;

    
    -- 5. Determine Classification and Reason
    IF v_final_score <= 30 THEN 
        SET v_classification = 'Legit Player';
        SET v_reason = 'Normal Gameplay';
    ELSEIF v_final_score <= 55 THEN 
        SET v_classification = 'Skilled Player';
        SET v_reason = 'High Skill Level';
    ELSE 
        -- Determine specific reason for high score
        IF v_speed_ratio > 1.1 THEN SET v_reason = 'Speedhack Detected';
        ELSEIF v_headshot_pct > v_max_headshot_pct THEN SET v_reason = 'Aimbot (Exceeds Max HS%)'; -- Using Benchmark
        ELSEIF NEW.ping > 80 AND v_accuracy > 35 THEN SET v_reason = 'Fake Lag / Silent Aim';
        ELSEIF v_kill_ratio > 3 THEN SET v_reason = 'Abnormal Kill Count';
        ELSE SET v_reason = 'Multiple Suspicious Factors';
        END IF;
        
        IF v_final_score <= 50 THEN SET v_classification = 'Suspected';
        ELSEIF v_final_score <= 70 THEN SET v_classification = 'High Risk (Under Review)';
        ELSE SET v_classification = 'Likely Hacker';
        END IF;
    END IF;
    
    -- 6. Insert into Behaviour Report
    INSERT INTO behaviour_report (
        player_id, match_id, 
        kill_score, headshot_score, speed_score, reaction_score, ping_score, -- New Columns
        behaviour_score, classification
    ) VALUES (
        NEW.player_id, NEW.match_id,
        v_kill_score, v_headshot_score, v_speed_score, v_reaction_score, v_ping_score,
        v_final_score, v_classification
    );
    
    -- 7. Insert into Reports
    INSERT INTO reports (match_id, player_id, status, reason)
    VALUES (NEW.match_id, NEW.player_id, v_classification, v_reason);

    -- 8. Insert into Reviews
    -- Calculate times reported (count existing reports + this new one)
    SELECT COUNT(*) INTO v_times_reported FROM reports WHERE player_id = NEW.player_id;

    INSERT INTO reviews (
        player_id, match_id, behaviour_score, verdict, times_reported
    ) VALUES (
        NEW.player_id, NEW.match_id, v_final_score, v_classification, v_times_reported
    );

    -- Update Player Status if necessary
    IF v_final_score > 50 THEN
        UPDATE players SET status = 'Under Review' WHERE player_id = NEW.player_id;
    END IF;
    IF v_final_score > 70 THEN
        UPDATE players SET status = 'Banned' WHERE player_id = NEW.player_id;
    END IF;

    -- 9. Insert into Penalty Table (Automated Punishment)
    IF v_final_score >= 50 THEN
        SELECT player_name INTO v_player_name FROM players WHERE player_id = NEW.player_id;
        
        IF v_final_score > 70 THEN SET v_punishment = 'Permanent Ban';
        ELSEIF v_final_score > 50 THEN SET v_punishment = 'Temporary Ban (30 Days)';
        ELSE SET v_punishment = 'Warning Issued';
        END IF;

        INSERT INTO penalty (player_id, player_name, final_status, behaviour_score, punishment)
        VALUES (NEW.player_id, v_player_name, v_classification, v_final_score, v_punishment);
    END IF;

END //
DELIMITER ;



-- 3.8 Complex queries based on Functions with exception handling
DELIMITER //
CREATE FUNCTION CalculateRiskRating(p_player_id INT) 
RETURNS VARCHAR(20)
READS SQL DATA
BEGIN
    DECLARE v_score DECIMAL(10,2);
    DECLARE v_ping INT;
    DECLARE v_times_reported INT;
    DECLARE v_composite_score DECIMAL(10,2);
    DECLARE v_risk_rating VARCHAR(20);
    DECLARE v_dummy INT;
    
    DECLARE EXIT HANDLER FOR 1365 RETURN 'No Data'; -- Division by 0 handler
    DECLARE EXIT HANDLER FOR SQLEXCEPTION RETURN 'Unknown';

    -- Fetch latest behaviour data for the player
    SELECT br.behaviour_score, b.ping, IFNULL(r.times_reported, 0)
    INTO v_score, v_ping, v_times_reported
    FROM behaviour_report br
    JOIN behaviour b ON br.match_id = b.match_id AND br.player_id = b.player_id
    LEFT JOIN reviews r ON br.match_id = r.match_id AND br.player_id = r.player_id
    WHERE br.player_id = p_player_id
    ORDER BY br.b_report_id DESC LIMIT 1;
    
    IF v_score IS NULL THEN
        -- Force division by zero to cleanly exit via the 1365 handler
        SET v_dummy = 1 / 0;
    END IF;

    -- Computes composite risk rating: score 60%, reports 25%, high ping deducts 10%
    SET v_composite_score = (v_score * 0.6) + (v_times_reported * 25);
    
    IF v_ping > 200 THEN
        SET v_composite_score = v_composite_score - 10;
    END IF;
    
    IF v_composite_score >= 80 THEN SET v_risk_rating = 'Critical Risk';
    ELSEIF v_composite_score >= 60 THEN SET v_risk_rating = 'High Risk';
    ELSEIF v_composite_score >= 40 THEN SET v_risk_rating = 'Moderate Risk';
    ELSEIF v_composite_score >= 20 THEN SET v_risk_rating = 'Low Risk';
    ELSE SET v_risk_rating = 'Clean';
    END IF;

    RETURN v_risk_rating;
END //
DELIMITER ;

--  Complex queries based on Procedures with exception handling
DELIMITER //
CREATE PROCEDURE ReviewPlayerStatus(
    IN p_player_id INT,
    OUT p_status_msg VARCHAR(255)
)
BEGIN
    DECLARE v_player_exists INT DEFAULT 0;
    DECLARE v_score DECIMAL(10,2);
    DECLARE v_new_status VARCHAR(50);
    DECLARE v_player_name VARCHAR(100);

    -- Exception handler for SQLEXCEPTION
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SET p_status_msg = 'ERROR: An unexpected database error occurred during review process.';
    END;

    -- Exception handler for custom signal (player not found)
    DECLARE EXIT HANDLER FOR SQLSTATE '45000'
    BEGIN
        SET p_status_msg = CONCAT('ERROR: Player ID ', p_player_id, ' not found in database.');
    END;

    -- Check if player exists
    START TRANSACTION;
    
    SELECT COUNT(*), MAX(player_name) INTO v_player_exists, v_player_name 
    FROM players WHERE player_id = p_player_id;

    IF v_player_exists = 0 OR v_player_name IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Player not found';
    END IF;

    -- Get latest behaviour score
    SELECT behaviour_score INTO v_score 
    FROM behaviour_report 
    WHERE player_id = p_player_id 
    ORDER BY b_report_id DESC LIMIT 1;

    -- Decide action
    IF v_score > 70 THEN
        SET v_new_status = 'Flagged for Ban';
    ELSEIF v_score >= 50 THEN
        SET v_new_status = 'Under Review';
    ELSE
        SET v_new_status = 'Cleared';
    END IF;

    -- Update player status
    UPDATE players SET status = v_new_status WHERE player_id = p_player_id;

    -- Insert log into reviews
    INSERT INTO reviews (player_id, match_id, behaviour_score, verdict, times_reported)
    VALUES (p_player_id, NULL, v_score, CONCAT('Manual Review: ', v_new_status), 0);

    COMMIT;
    
    SET p_status_msg = CONCAT('Player ', v_player_name, ' reviewed - status escalated to ', v_new_status);
END //
DELIMITER ;

-- Complex queries based on Cursors
DELIMITER //
CREATE PROCEDURE GeneratePenaltyAuditReport()
BEGIN
    DECLARE v_done INT DEFAULT FALSE;
    DECLARE v_player_name VARCHAR(100);
    DECLARE v_punishment VARCHAR(100);
    
    DECLARE v_total_bans INT DEFAULT 0;
    DECLARE v_total_warnings INT DEFAULT 0;
    
    -- Declare the cursor reading from the penalty table
    DECLARE cur_penalties CURSOR FOR 
        SELECT player_name, punishment FROM penalty;
        
    -- Declare 'Not Found' handler to know when to stop looping
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = TRUE;

    -- Create a temporary table to store the final report text
    DROP TEMPORARY TABLE IF EXISTS temp_audit_report;
    CREATE TEMPORARY TABLE temp_audit_report (report_line VARCHAR(255));

    INSERT INTO temp_audit_report (report_line) VALUES ('--- PENALTY AUDIT START ---');

    OPEN cur_penalties;

    read_loop: LOOP
        FETCH cur_penalties INTO v_player_name, v_punishment;
        
        IF v_done THEN
            LEAVE read_loop;
        END IF;

        -- Log individual actions to temporary table
        INSERT INTO temp_audit_report (report_line) 
        VALUES (CONCAT('Action taken on ', v_player_name, ': ', v_punishment));

        -- Tally up the totals
        IF v_punishment LIKE '%Ban%' THEN
            SET v_total_bans = v_total_bans + 1;
        ELSEIF v_punishment LIKE '%Warning%' THEN
            SET v_total_warnings = v_total_warnings + 1;
        END IF;
    END LOOP;

    CLOSE cur_penalties;

    -- Log totals to temporary table
    INSERT INTO temp_audit_report (report_line) VALUES ('--- PENALTY AUDIT SUMMARY ---');
    INSERT INTO temp_audit_report (report_line) VALUES (CONCAT('Total Bans Issued: ', v_total_bans));
    INSERT INTO temp_audit_report (report_line) VALUES (CONCAT('Total Warnings Issued: ', v_total_warnings));

    -- Output the final report using a standard SELECT (can be read by check_results if needed)
    SELECT report_line AS 'Penalty Audit Report' FROM temp_audit_report;
    
    DROP TEMPORARY TABLE temp_audit_report;
END //
DELIMITER ;

