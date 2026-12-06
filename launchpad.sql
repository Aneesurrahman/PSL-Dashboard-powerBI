

CREATE TABLE psl_ball_by_ball_raw (
    unnamed_0 TEXT,
    team TEXT,
    over_number TEXT,
    ball_number TEXT,
    batter TEXT,
    bowler TEXT,
    non_striker TEXT,
    batter_runs TEXT,
    runs_extras TEXT,
    byes TEXT,
    legbyes TEXT,
    noballs TEXT,
    penalty TEXT,
    wides TEXT,
    nonboundry_runs TEXT,
    total_runs TEXT,
    wickets TEXT,
    wicket_type TEXT,
    fielders_for_wicket TEXT,
    player_out TEXT,
    review_by TEXT,
    batter_review TEXT,
    review_decision TEXT,
    review_umpire TEXT,
    review_type TEXT,
    review_umpire_call TEXT,
    target_runs TEXT,
    target_overs TEXT,
    dates TEXT,
    match_type TEXT,
    gender TEXT,
    overs TEXT,
    venue TEXT,
    season TEXT,
    event_match_number TEXT,
    toss_decision TEXT,
    official_umpires TEXT,
    opposition TEXT,
    team_type TEXT,
    team_a_players TEXT,
    team_b_players TEXT,
    toss_winner TEXT,
    winner TEXT,
    motm TEXT,
    outcome_by_runs TEXT,
    outcome_by_wickets TEXT,
    replacement TEXT,
    replacement_in TEXT,
    replacement_out TEXT,
    replacement_reason TEXT,
    replacement_role TEXT,
    sub_in TEXT,
    sub_out TEXT,
    sub_team TEXT,
    sub_reason TEXT
);

SELECT COUNT(*) AS total_records
FROM public.psl_ball_by_ball_raw;

SELECT
    season,
    COUNT(*) AS total_ball_records
FROM psl_ball_by_ball_raw
GROUP BY season
ORDER BY season;

SELECT COUNT(*) AS total_players
FROM (
    SELECT batter AS player_name
    FROM psl_ball_by_ball_raw

    UNION

    SELECT bowler
    FROM psl_ball_by_ball_raw

    UNION

    SELECT non_striker
    FROM psl_ball_by_ball_raw

    UNION

    SELECT player_out
    FROM psl_ball_by_ball_raw
) AS players
WHERE player_name IS NOT NULL
  AND TRIM(player_name) <> ''
  AND TRIM(player_name) <> '0';

  SELECT DISTINCT team
FROM psl_ball_by_ball_raw
WHERE team IS NOT NULL
ORDER BY team;

SELECT COUNT(*) AS distinct_matches
FROM (
    SELECT DISTINCT
        season,
        dates,
        event_match_number,
        team_a_players,
        team_b_players
    FROM psl_ball_by_ball_raw
) AS matches;


CREATE TABLE psl_matches AS
SELECT
    ROW_NUMBER() OVER (
        ORDER BY season, dates, venue,
                 LEAST(team, opposition),
                 GREATEST(team, opposition)
    ) AS match_id,

    season,
    dates::DATE AS match_date,
    venue,

    LEAST(team, opposition) AS team_1,
    GREATEST(team, opposition) AS team_2,

    MAX(NULLIF(winner, '0')) AS winner,
    MAX(NULLIF(toss_winner, '0')) AS toss_winner,
    MAX(NULLIF(motm, '0')) AS player_of_match,

    MAX(NULLIF(event_match_number, '0')) AS event_match_number,

    MAX(NULLIF(outcome_by_runs, '0')) AS outcome_by_runs,
    MAX(NULLIF(outcome_by_wickets, '0')) AS outcome_by_wickets

FROM psl_ball_by_ball_raw

GROUP BY
    season,
    dates,
    venue,
    LEAST(team, opposition),
    GREATEST(team, opposition);

SELECT COUNT(*) AS total_matches
FROM psl_matches;

SELECT *
FROM psl_matches
ORDER BY season, match_date
LIMIT 10;


CREATE TABLE psl_teams AS

SELECT DISTINCT team_name
FROM (
    SELECT team AS team_name
    FROM psl_ball_by_ball_raw

    UNION

    SELECT opposition
    FROM psl_ball_by_ball_raw

    UNION

    SELECT toss_winner
    FROM psl_ball_by_ball_raw

    UNION

    SELECT winner
    FROM psl_ball_by_ball_raw
) AS all_teams

WHERE team_name IS NOT NULL
  AND TRIM(team_name) <> ''
  AND TRIM(team_name) <> '0';

  SELECT COUNT(*) AS total_teams
FROM psl_teams;

SELECT *
FROM psl_teams
ORDER BY team_name;



CREATE TABLE psl_players AS

WITH player_sources AS (

    -- Individual player columns
    SELECT batter AS player_name
    FROM psl_ball_by_ball_raw

    UNION ALL

    SELECT bowler
    FROM psl_ball_by_ball_raw

    UNION ALL

    SELECT non_striker
    FROM psl_ball_by_ball_raw

    UNION ALL

    SELECT player_out
    FROM psl_ball_by_ball_raw

    UNION ALL

    SELECT motm
    FROM psl_ball_by_ball_raw

    UNION ALL

    SELECT replacement_in
    FROM psl_ball_by_ball_raw

    UNION ALL

    SELECT replacement_out
    FROM psl_ball_by_ball_raw

    UNION ALL

    SELECT sub_in
    FROM psl_ball_by_ball_raw

    UNION ALL

    SELECT sub_out
    FROM psl_ball_by_ball_raw

    UNION ALL

    -- Extract individual names from team squad lists
    SELECT TRIM(player_name)
    FROM psl_ball_by_ball_raw,
    LATERAL regexp_split_to_table(
        replace(
            replace(
                replace(team_a_players, '[', ''),
                ']', ''
            ),
            chr(39), ''
        ),
        ','
    ) AS player_name

    UNION ALL

    SELECT TRIM(player_name)
    FROM psl_ball_by_ball_raw,
    LATERAL regexp_split_to_table(
        replace(
            replace(
                replace(team_b_players, '[', ''),
                ']', ''
            ),
            chr(39), ''
        ),
        ','
    ) AS player_name
)

SELECT
    ROW_NUMBER() OVER (ORDER BY player_name) AS player_id,
    player_name
FROM (
    SELECT DISTINCT TRIM(player_name) AS player_name
    FROM player_sources
    WHERE player_name IS NOT NULL
      AND TRIM(player_name) <> ''
      AND TRIM(player_name) <> '0'
) AS unique_players;


SELECT COUNT(*) AS total_players
FROM psl_players;

SELECT *
FROM psl_players
ORDER BY player_name
LIMIT 50;

SELECT *
FROM psl_players
WHERE player_name ILIKE '%Babar%';


CREATE TABLE psl_batting_stats AS

SELECT
    season,
    team,
    batter AS player_name,

    SUM(batter_runs::INTEGER) AS total_runs,

    COUNT(*) FILTER (
        WHERE COALESCE(wides::INTEGER, 0) = 0
    ) AS balls_faced,

    COUNT(*) FILTER (
        WHERE batter_runs::INTEGER = 4
    ) AS fours,

    COUNT(*) FILTER (
        WHERE batter_runs::INTEGER = 6
    ) AS sixes,

    COUNT(*) FILTER (
        WHERE player_out = batter
          AND wicket_type IN (
              'bowled',
              'caught',
              'caught and bowled',
              'lbw',
              'stumped',
              'hit wicket',
              'run out',
              'obstructing the field'
          )
    ) AS dismissals,

    ROUND(
        SUM(batter_runs::NUMERIC) * 100 /
        NULLIF(
            COUNT(*) FILTER (
                WHERE COALESCE(wides::INTEGER, 0) = 0
            ), 0
        ),
        2
    ) AS strike_rate

FROM psl_ball_by_ball_raw

WHERE batter IS NOT NULL
  AND TRIM(batter) <> ''
  AND batter_runs ~ '^[0-9]+$'

GROUP BY season, team, batter;


SELECT COUNT(*) AS batting_records
FROM psl_batting_stats;


SELECT
    season,
    player_name,
    team,
    total_runs,
    fours,
    sixes,
    strike_rate
FROM psl_batting_stats
ORDER BY total_runs DESC
LIMIT 20;

SELECT
    season,
    player_name,
    team,
    total_runs
FROM psl_batting_stats
WHERE total_runs >= 100
ORDER BY total_runs DESC;



CREATE TABLE psl_bowling_stats AS

WITH bowling_calculations AS (
    SELECT
        season,
        opposition AS team,
        bowler AS player_name,

        -- Runs charged to the bowler
        SUM(
            COALESCE(NULLIF(total_runs, '')::INTEGER, 0)
            - COALESCE(NULLIF(byes, '')::INTEGER, 0)
            - COALESCE(NULLIF(legbyes, '')::INTEGER, 0)
            - COALESCE(NULLIF(penalty, '')::INTEGER, 0)
        ) AS runs_conceded,

        -- Legal deliveries
        COUNT(*) FILTER (
            WHERE COALESCE(NULLIF(wides, '')::INTEGER, 0) = 0
              AND COALESCE(NULLIF(noballs, '')::INTEGER, 0) = 0
        ) AS legal_balls,

        -- Wickets credited to the bowler
        COUNT(*) FILTER (
            WHERE wicket_type IN (
                'bowled',
                'caught',
                'caught and bowled',
                'lbw',
                'stumped',
                'hit wicket'
            )
        ) AS wickets

    FROM psl_ball_by_ball_raw

    WHERE bowler IS NOT NULL
      AND TRIM(bowler) <> ''
      AND opposition IS NOT NULL

    GROUP BY season, opposition, bowler
)

SELECT
    season,
    team,
    player_name,
    runs_conceded,
    legal_balls,
    ROUND(legal_balls / 6.0, 2) AS overs_bowled,
    wickets,

    ROUND(
        runs_conceded * 6.0 /
        NULLIF(legal_balls, 0),
        2
    ) AS economy_rate

FROM bowling_calculations;

SELECT COUNT(*) AS bowling_records
FROM psl_bowling_stats;

SELECT
    season,
    player_name,
    team,
    wickets,
    runs_conceded,
    overs_bowled,
    economy_rate
FROM psl_bowling_stats
ORDER BY wickets DESC
LIMIT 5;

SELECT *
FROM (
    SELECT
        season,
        player_name,
        team,
        wickets,
        economy_rate,

        RANK() OVER (
            PARTITION BY season
            ORDER BY wickets DESC
        ) AS bowling_rank

    FROM psl_bowling_stats
) AS ranked_bowlers

WHERE bowling_rank <= 5
ORDER BY season, bowling_rank;



CREATE TABLE psl_fielding_stats AS

SELECT
    season,
    opposition AS team,
    TRIM(fielders_for_wicket) AS player_name,

    COUNT(*) FILTER (
        WHERE LOWER(TRIM(wicket_type)) = 'caught'
    ) AS catches,

    COUNT(*) FILTER (
        WHERE LOWER(TRIM(wicket_type)) = 'stumped'
    ) AS stumpings,

    COUNT(*) FILTER (
        WHERE LOWER(TRIM(wicket_type)) = 'run out'
    ) AS run_outs,

    COUNT(*) FILTER (
        WHERE LOWER(TRIM(wicket_type)) IN (
            'caught',
            'stumped',
            'run out'
        )
    ) AS total_dismissals

FROM psl_ball_by_ball_raw

WHERE fielders_for_wicket IS NOT NULL
  AND TRIM(fielders_for_wicket) <> ''
  AND TRIM(fielders_for_wicket) <> '0'
  AND wicket_type IS NOT NULL

GROUP BY
    season,
    opposition,
    TRIM(fielders_for_wicket);

SELECT COUNT(*) AS fielding_records
FROM psl_fielding_stats;

SELECT *
FROM psl_fielding_stats
ORDER BY total_dismissals DESC
LIMIT 10;

SELECT *
FROM (
    SELECT
        season,
        player_name,
        team,
        catches,
        stumpings,
        run_outs,
        total_dismissals,

        RANK() OVER (
            PARTITION BY season
            ORDER BY total_dismissals DESC
        ) AS fielding_rank

    FROM psl_fielding_stats
) AS ranked_fielders

WHERE fielding_rank <= 5
ORDER BY season, fielding_rank;


CREATE TABLE psl_season_points AS

WITH team_matches AS (

    -- Team 1 participation
    SELECT
        season,
        match_id,
        team_1 AS team_name,
        winner
    FROM psl_matches

    UNION ALL

    -- Team 2 participation
    SELECT
        season,
        match_id,
        team_2 AS team_name,
        winner
    FROM psl_matches
),

standings AS (
    SELECT
        season,
        team_name,

        COUNT(*) AS matches_played,

        COUNT(*) FILTER (
            WHERE winner = team_name
        ) AS matches_won,

        COUNT(*) FILTER (
            WHERE winner IS NOT NULL
              AND winner <> team_name
        ) AS matches_lost,

        COUNT(*) FILTER (
            WHERE winner IS NULL
        ) AS no_results

    FROM team_matches
    GROUP BY season, team_name
)

SELECT
    season,
    team_name,
    matches_played,
    matches_won,
    matches_lost,
    no_results,
    matches_won * 2 AS points

FROM standings;

SELECT *
FROM psl_season_points
ORDER BY season, points DESC, matches_won DESC;

SELECT *
FROM psl_season_points
WHERE season = '2023/24'
ORDER BY points DESC, matches_won DESC;

SELECT
    season,
    COUNT(*) AS total_teams
FROM psl_season_points
GROUP BY season
ORDER BY season;

WITH final_candidates AS (
    SELECT
        season,
        match_date,
        venue,
        team_1,
        team_2,
        winner,
        player_of_match,

        ROW_NUMBER() OVER (
            PARTITION BY season
            ORDER BY match_date DESC, match_id DESC
        ) AS match_rank

    FROM psl_matches
)

SELECT
    season,
    match_date,
    venue,
    team_1,
    team_2,
    winner,
    player_of_match
FROM final_candidates
WHERE match_rank = 1
ORDER BY season;

SELECT
    season,
    player_name,
    team,
    total_runs,
    fours,
    sixes
FROM psl_batting_stats
ORDER BY season, total_runs DESC;



CREATE TABLE psl_batting_innings AS

SELECT
    ROW_NUMBER() OVER (
        ORDER BY season, dates, venue, team, opposition, batter
    ) AS innings_id,

    season,
    dates::DATE AS match_date,
    venue,
    event_match_number,
    team,
    opposition,
    batter AS player_name,

    SUM(batter_runs::INTEGER) AS runs,

    COUNT(*) FILTER (
        WHERE COALESCE(wides::INTEGER, 0) = 0
    ) AS balls_faced,

    COUNT(*) FILTER (
        WHERE batter_runs::INTEGER = 4
    ) AS fours,

    COUNT(*) FILTER (
        WHERE batter_runs::INTEGER = 6
    ) AS sixes

FROM psl_ball_by_ball_raw

WHERE batter IS NOT NULL
  AND TRIM(batter) <> ''
  AND batter_runs ~ '^[0-9]+$'

GROUP BY
    season,
    dates,
    venue,
    event_match_number,
    team,
    opposition,
    batter;

SELECT COUNT(*) AS total_innings_records
FROM psl_batting_innings;

SELECT
    season,
    match_date,
    player_name,
    team,
    runs,
    fours,
    sixes
FROM psl_batting_innings
ORDER BY runs DESC
LIMIT 20;

SELECT
    season,
    player_name,
    COUNT(*) AS centuries
FROM psl_batting_innings
WHERE runs >= 100
GROUP BY season, player_name
ORDER BY season, centuries DESC;


CREATE TABLE psl_season_player_records AS

SELECT
    season,
    player_name,

    SUM(runs) AS total_runs,
    SUM(fours) AS total_fours,
    SUM(sixes) AS total_sixes,

    COUNT(*) FILTER (
        WHERE runs >= 100
    ) AS total_hundreds,

    MAX(runs) AS highest_score

FROM psl_batting_innings

GROUP BY season, player_name;


SELECT *
FROM (
    SELECT
        season,
        player_name,
        total_hundreds,
        RANK() OVER (
            PARTITION BY season
            ORDER BY total_hundreds DESC
        ) AS player_rank
    FROM psl_season_player_records
) AS records
WHERE player_rank = 1
  AND total_hundreds > 0
ORDER BY season;

SELECT *
FROM (
    SELECT
        season,
        player_name,
        total_fours,
        RANK() OVER (
            PARTITION BY season
            ORDER BY total_fours DESC
        ) AS player_rank
    FROM psl_season_player_records
) AS records
WHERE player_rank = 1
ORDER BY season;

SELECT *
FROM (
    SELECT
        season,
        player_name,
        total_sixes,
        RANK() OVER (
            PARTITION BY season
            ORDER BY total_sixes DESC
        ) AS player_rank
    FROM psl_season_player_records
) AS records
WHERE player_rank = 1
ORDER BY season;



CREATE TABLE psl_seasons AS

SELECT
    season,
    COUNT(*) AS total_matches
FROM psl_matches
WHERE season IS NOT NULL
GROUP BY season
ORDER BY season;


SELECT *
FROM psl_seasons
ORDER BY season;

SELECT
    table_name
FROM information_schema.tables
WHERE table_schema = 'public'
  AND table_type = 'BASE TABLE'
ORDER BY table_name;

SELECT 'psl_ball_by_ball_raw' AS table_name,
       COUNT(*) AS total_records FROM psl_ball_by_ball_raw

UNION ALL
SELECT 'psl_matches', COUNT(*) FROM psl_matches

UNION ALL
SELECT 'psl_teams', COUNT(*) FROM psl_teams

UNION ALL
SELECT 'psl_players', COUNT(*) FROM psl_players

UNION ALL
SELECT 'psl_batting_stats', COUNT(*) FROM psl_batting_stats

UNION ALL
SELECT 'psl_bowling_stats', COUNT(*) FROM psl_bowling_stats

UNION ALL
SELECT 'psl_fielding_stats', COUNT(*) FROM psl_fielding_stats

UNION ALL
SELECT 'psl_season_points', COUNT(*) FROM psl_season_points

UNION ALL
SELECT 'psl_batting_innings', COUNT(*) FROM psl_batting_innings

UNION ALL
SELECT 'psl_season_player_records', COUNT(*) FROM psl_season_player_records

UNION ALL
SELECT 'psl_seasons', COUNT(*) FROM psl_seasons;


SELECT *
FROM psl_seasons
ORDER BY season;

SELECT
    table_name,
    column_name,
    data_type
FROM information_schema.columns
WHERE table_schema = 'public'
  AND table_name LIKE 'psl_%'
ORDER BY table_name, ordinal_position;


SELECT
    table_name,
    column_name,
    data_type
FROM information_schema.columns
WHERE table_schema = 'public'
  AND table_name LIKE 'psl_%'
ORDER BY table_name, ordinal_position;



SELECT
    table_name,
    column_name,
    data_type
FROM information_schema.columns
WHERE table_schema = 'public'
  AND table_name LIKE 'psl_%'
ORDER BY
    table_name,
    ordinal_position;

	SELECT
    table_name,
    column_name,
    data_type
FROM information_schema.columns
WHERE table_schema = 'public'
  AND table_name LIKE 'psl_%'
  AND table_name <> 'psl_ball_by_ball_raw'
ORDER BY
    table_name,
    ordinal_position;



SELECT
    table_name,
    column_name,
    data_type
FROM information_schema.columns
WHERE table_schema = 'public'
  AND table_name IN (
      'psl_bowling_stats',
      'psl_fielding_stats',
      'psl_matches',
      'psl_players',
      'psl_season_player_records',
      'psl_season_points',
      'psl_seasons',
      'psl_teams'
  )
ORDER BY table_name, ordinal_position;




SELECT
    table_name,
    STRING_AGG(column_name, ', ' ORDER BY ordinal_position)
        AS all_columns
FROM information_schema.columns
WHERE table_schema = 'public'
  AND table_name LIKE 'psl_%'
  AND table_name <> 'psl_ball_by_ball_raw'
GROUP BY table_name
ORDER BY table_name;




-- Check duplicate seasons
SELECT season, COUNT(*)
FROM psl_seasons
GROUP BY season
HAVING COUNT(*) > 1;

-- Check duplicate teams
SELECT team_name, COUNT(*)
FROM psl_teams
GROUP BY team_name
HAVING COUNT(*) > 1;

-- Check duplicate players
SELECT player_name, COUNT(*)
FROM psl_players
GROUP BY player_name
HAVING COUNT(*) > 1;


SELECT
    'psl_seasons' AS table_name,
    COUNT(*) FILTER (WHERE season IS NULL) AS missing_values
FROM psl_seasons

UNION ALL

SELECT
    'psl_teams',
    COUNT(*) FILTER (WHERE team_name IS NULL)
FROM psl_teams

UNION ALL

SELECT
    'psl_players',
    COUNT(*) FILTER (WHERE player_name IS NULL)
FROM psl_players;



SELECT
    'Seasons' AS dimension,
    COUNT(*) AS duplicate_groups
FROM (
    SELECT season
    FROM psl_seasons
    GROUP BY season
    HAVING COUNT(*) > 1
) AS d

UNION ALL

SELECT
    'Teams',
    COUNT(*)
FROM (
    SELECT team_name
    FROM psl_teams
    GROUP BY team_name
    HAVING COUNT(*) > 1
) AS d

UNION ALL

SELECT
    'Players',
    COUNT(*)
FROM (
    SELECT player_name
    FROM psl_players
    GROUP BY player_name
    HAVING COUNT(*) > 1
) AS d;


SELECT
    season,
    match_id,
    match_date,
    team_1,
    team_2,
    winner,
    event_match_number
FROM psl_matches
WHERE event_match_number ILIKE '%final%'
ORDER BY season;

SELECT DISTINCT
    season,
    event_match_number
FROM psl_matches
ORDER BY season, event_match_number;


WITH RankedMatches AS (
    SELECT
        season,
        match_id,
        match_date,
        team_1,
        team_2,
        winner,
        event_match_number,
        ROW_NUMBER() OVER (
            PARTITION BY season
            ORDER BY match_date DESC, match_id DESC
        ) AS match_rank
    FROM psl_matches
)
SELECT
    season,
    match_id,
    match_date,
    team_1,
    team_2,
    winner,
    event_match_number
FROM RankedMatches
WHERE match_rank <= 3
ORDER BY season, match_date DESC;


SELECT
    season,
    COUNT(*) AS total_matches,
    MIN(match_date) AS first_match,
    MAX(match_date) AS last_match
FROM psl_matches
GROUP BY season
ORDER BY season;

