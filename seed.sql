USE dbms_1;

-- 1. Insert Players
INSERT INTO players (player_name, rank_tier, level, account_created_date, status) VALUES
('Naruto',   'Diamond',  90, '2023-05-10', 'Legit'),
('Goku',     'Diamond',  99, '2022-11-20', 'Legit'),
('Luffy',    'Gold',     65, '2024-02-14', 'Legit'),
('Ichigo',   'Platinum', 78, '2023-09-01', 'Legit'),
('Sasuke',   'Diamond',  92, '2023-03-18', 'Legit'),
('Zoro',     'Gold',     70, '2024-06-25', 'Legit'),
('Vegeta',   'Platinum', 88, '2023-07-30', 'Legit'),
('Eren',     'Silver',   45, '2025-01-11', 'Legit'),
('Gon',      'Bronze',   20, '2025-08-05', 'Legit'),
('Killua',   'Silver',   35, '2025-03-22', 'Legit'),
('Sanji',    NULL,       NULL, NULL,         NULL);

SELECT '=== PLAYERS ===' AS 'Table';
SELECT * FROM players;

-- 2. Insert Global Benchmarks
INSERT IGNORE INTO global_benchmark (match_type, expected_kills, max_speed_allowed, avg_reaction_time, max_headshot_pct) VALUES
('Tournament', 25, 7.5, 150.00, 60.00),
('Ranked',     15, 7.5, 180.00, 75.00),
('Classic',    20, 7.5, 200.00, 65.00);

SELECT '=== GLOBAL BENCHMARK ===' AS 'Table';
SELECT * FROM global_benchmark;

-- 3. Insert Matches
INSERT INTO matches (match_type, date_played) VALUES
('Tournament', '2026-03-01 18:00:00'),
('Ranked',     '2026-03-02 20:30:00'),
('Classic',    '2026-03-03 10:00:00');

SELECT '=== MATCHES ===' AS 'Table';
SELECT * FROM matches;

-- 4. Insert Behaviour
INSERT INTO behaviour (player_id, match_id, kills, headshots, accuracy, speed, reaction_time, ping) VALUES
(1,  1, 27, 15, 53.00, 7.2, 153.00,  22),
(2,  1, 80, 75, 99.00, 9.9,  10.00,   5),
(3,  2, 14,  6, 40.00, 6.0, 190.00,  35),
(4,  3, 19,  9, 46.00, 6.8, 195.00,  28),
(5,  1, 45, 42, 96.00, 9.6,  55.00,  12),
(6,  2, 21, 11, 50.00, 7.0, 178.00,  30),
(7,  3, 38, 35, 92.00, 9.2,  65.00,  18),
(8,  2, 13,  5, 38.00, 5.5, 210.00, 115),
(9,  3,  4,  1, 15.00, 4.0, 350.00,  55),
(10, 1, 16,  7, 42.00, 6.3, 188.00, 125);

SELECT '=== BEHAVIOUR (RAW INPUTS) ===' AS 'Table';
SELECT * FROM behaviour;
