-- Every finished regular season has 30 teams with 82 games each.
-- Each row returned is a team with the wrong number of games, or a season with
-- the wrong number of teams.
--   fewer than 82: game dates are missing; rerun them (docs/runbook.md)
--   83: a game that does not count in the standings (the NBA Cup final) is
--       tagged as a regular-season game
-- The season in progress is skipped.

with per_team as (
    select
        season,
        team_id,
        count(*) as games
    from {{ ref('fct_team_game') }}
    where is_regular_season
      and season < {{ current_season(ref('fct_team_game')) }}
    group by season, team_id
)

select season, team_id, games, 'team games' as problem
from per_team
where games <> 82

union all

select season, cast(null as string), count(*), 'teams in season'
from per_team
group by season
having count(*) <> 30