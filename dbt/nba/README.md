# dbt project `nba`

Builds the gold layer from the silver Delta tables on a Databricks SQL warehouse.

    sources  nba.silver        games, team_game_stats, player_game_stats     (models/_sources.yml)
             nba.bronze        scoreboard (for ESPN's season calendar)
    staging  nba.staging       views    stg_games, stg_team_game_stats, stg_player_game_stats,
                                        stg_schedule_dates
    seeds    nba.staging       tables   team_conferences (30 teams: conference, division),
                                        mvp_votes (MVP voting results per finished season)
    inter.   nba.intermediate  view     int_team_game_with_opponent
    gold     nba.gold          tables   dim_team, dim_player, fct_team_game, fct_player_game,
                                        mart_daily_leaders, mart_team_form, mart_standings_history,
                                        mart_home_away, mart_player_consistency, mart_back_to_back_impact,
                                        time_spine_daily, playoff_outcomes, mart_contender_snapshot,
                                        mart_player_season_history, mart_mvp_race
    metrics  (semantic layer)           17 MetricFlow metrics on the facts and dims  (models/marts/_metrics.yml)

`dbt build` runs 20 models, 2 seeds and 139 data tests (dbt_utils 1.4.1). Each
model's tests run right after it; a failure skips everything downstream.

## Gold tables

Every table and column is described in `models/marts/_marts.yml`; shared metric
definitions (net rating, true shooting %, game score, ...) are in
`models/_docs.md`. `persist_docs` writes them to Unity Catalog as comments.

| Table | One row per | Use it for |
|---|---|---|
| `dim_team` | team (30) | team names, conference, division |
| `dim_player` | player who has appeared in a box score | player name, position, current team |
| `fct_team_game` | team per completed game (2 per game) | any team-level query: ratings, pace, rest |
| `fct_player_game` | player per completed game, DNPs included | any player-level query |
| `mart_daily_leaders` | top-10 player per game date | "best performances last night" |
| `mart_team_form` | team, as of the latest game | current standings, last-10 form |
| `mart_standings_history` | team per date with regular-season games | standings and net-rating trends over the season |
| `mart_home_away` | team | home vs away record and net rating |
| `mart_back_to_back_impact` | team | second night of back-to-backs vs rested games |
| `mart_player_consistency` | player with 10+ games | scoring average and spread |
| `time_spine_daily` | calendar day | MetricFlow's time spine |
| `playoff_outcomes` | team per finished season | forecast labels: playoff round reached, champion |
| `mart_contender_snapshot` | team per date with regular-season games | contenders forecast: net rating and standings on every date |
| `mart_player_season_history` | player per date, from their first game | a player's season to date, and progress to the 65-game rule |
| `mart_mvp_race` | player in the MVP pool per date | MVP forecast: `mvp_index_v1` and rank against the pool |

Model descriptions for the forecast models are in `models/marts/_forecast.yml`.

The marts count regular-season games only. The season-level marts (team form,
home/away, back-to-back, consistency) count the current season, the highest
regular-season `season` (`macros/current_season.sql`); `mart_standings_history`
and the facts keep every season, as do the forecast models. Silver holds every
season from 2021-22 on.

## Singular tests

| Test | Fails when |
|---|---|
| `tests/assert_scheduled_dates_loaded.sql` | a date ESPN schedules games on, from `season_start` to yesterday, has no final game in silver |
| `tests/assert_standings_history_matches_team_form.sql` | the latest standings in `mart_standings_history` differ from `mart_team_form` |
| `tests/assert_full_regular_seasons.sql` | a team in a finished season does not have 82 regular-season games |
| `tests/assert_playoff_outcomes_shape.sql` | a finished postseason does not have 16 teams, 2 conference finalists per conference, 2 finalists and 1 champion |
| `tests/assert_contender_snapshot_matches_season_totals.sql` | on a season's last date, a team's net rating in `mart_contender_snapshot` differs from the season's, computed from `fct_team_game` |
| `tests/assert_player_history_matches_consistency.sql` | the latest date of `mart_player_season_history` differs from `mart_player_consistency` |

What to do when one fails: `docs/runbook.md`.

## Vars

Set in `dbt_project.yml`:

| Var | Meaning |
|---|---|
| `season_start` | First day of the regular season. Same date as `SEASON_START` in `src/nba/config.py`; change both each season. |
| `schedule_exceptions` | Scheduled dates with no final game on purpose (every game postponed), skipped by the schedule test. |
| `non_standings_games` | Games ESPN tags as regular season that do not count in the standings (the NBA Cup final). |
| `mvp_index_v1_weights` | Weights of the MVP index. A versioned definition: new weights get a new name (`v2`), after a backtest. |
| `mvp_pool_min_minutes` | Minutes a game a player must average to be in the MVP pool. |
| `mvp_65_game_rule_from_season` | First season (ending year) of the 65-game rule. |

## Backtests

`analyses/backtest_contenders.sql` and `analyses/backtest_mvp.sql` score the two
forecasts on finished seasons, at the first date every team had played 41
games. They are analyses, not models: `dbt compile` them and run the SQL from
`target/compiled/nba/analyses/` in the SQL editor.

## Run

In production the `dbt_build` task of the `nba_daily` job runs
`dbt deps`, `dbt seed`, `dbt build` in this folder.

From a laptop, with the project's virtual environment active:

    cd dbt/nba
    dbt deps
    dbt build            # everything
    dbt build -s +mart_team_form   # one mart and what it needs

`~/.dbt/profiles.yml` needs a profile named `nba`:

```yaml
nba:
  target: dev
  outputs:
    dev:
      type: databricks
      host: <workspace>.cloud.databricks.com
      http_path: /sql/1.0/warehouses/<warehouse-id>
      token: <personal access token>
      catalog: nba
      schema: gold
      threads: 1
    prod:
      # the same connection settings as dev
```

The token is a secret: keep it in `~/.dbt`, never in this repository.

`macros/generate_schema_name.sql` prefixes `dev_` for the `dev` target only, so
a plain `dbt build` from the laptop writes `nba.dev_staging`, `nba.dev_intermediate`
and `nba.dev_gold` and never production. Every other target, including the job's
and `--target prod`, uses the schemas as named; type `--target prod` only for a
deliberate production build.
