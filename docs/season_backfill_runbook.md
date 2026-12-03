# Runbook: `nba_backfill`

## one season's run time
Each run covers Oct 1 to Jun 30 (273 dates, 274 in a leap year), one season per run.

| season  | full_run    | seconds | total_games |
|---------|-------------|---------|-------------|
| 2021-22 | 1h 45m 30s  | 6,330   | 1401        |
| 2022-23 | 1h 45m 48s  | 6,348   | 1390        |
| 2023-24 | 1h 49m 47s  | 6,587   | 1395        |

- per date: ~23 s on average (run time / 273)
- cost model: ~20 s per date, games or not, + ~0.6 s per game
  - so ~85% of a run is the fixed cost per date; the game count barely moves it
  - from the trial week (2025-04-13 to 04-20): days with no games took 18-22 s
  - the first date of a run is slow (82 s in the trial): start-up, not games
- expect ~1h 46m to 1h 50m for each remaining season, ~9h for all five
- set the job timeout to 2.5h: enough headroom, still catches a hung run
- trimming the range does not save much: starting at opening night instead of Oct 1 saves ~10 min

## after each season's run
The next `nba_daily` run builds dbt over the new season. Check it before then
(see docs/issues.md, issues 39-43, for the 2026-12-03 failure):
1. run `dbt build --select stg_games+` on the dev target
2. `assert_full_regular_seasons` shows two teams with 83 games: the NBA Cup
   final (from 2023-24 on). Add its `game_id` to `non_standings_games` in
   `dbt_project.yml`
3. any other row: missing dates (fewer than 82) or another game that does not
   count; rerun the dates or add the id
4. a season with only some dates loaded fails the test until it is complete,
   and with it the daily `dbt_build`: don't leave a season half loaded
5. don't start a run that overlaps the daily job at 11:00 SAST (both MERGE into silver)

## to-do
- explore how the number of games per date vary and if theres a scheduling pattern where certain dates get most games than others

## how ESPN typed each kind of game
- regular_season = 2
- pre_season = 1 ['not confirmed']
- play_in = 5
- playoffs = 3
