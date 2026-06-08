USE dbms_1;

-- Disable foreign key checks to allow truncation
SET FOREIGN_KEY_CHECKS = 0;

-- Clear all tables
TRUNCATE TABLE reviews;
TRUNCATE TABLE penalty;
TRUNCATE TABLE reports;
TRUNCATE TABLE behaviour_report;
TRUNCATE TABLE behaviour;
TRUNCATE TABLE matches;
TRUNCATE TABLE players;
TRUNCATE TABLE global_benchmark;

-- Re-enable foreign key checks
SET FOREIGN_KEY_CHECKS = 1;

SELECT 'All data cleared successfully.' as status;
