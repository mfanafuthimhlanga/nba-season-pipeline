-- A player's season to date after each date: one row per player per date on
-- which any regular-season game was played, starting from the player's first
-- game of the season. Same pattern as mart_standings_history: a running total
-- per game, carried forward on nights the player did not play.

with played as (
    select season, player_id, team_id, game_date, minutes, pts, fga, fta, game_score
    from {{ ref('fct_player_game') }}
    where is_regular_season
      and not did_not_play
),

running as (
    select
        season,
        player_id,
        game_date,
        team_id,
        count(*)                                                        over to_date as games_played,
        sum(case when minutes >= 20 then 1 else 0 end)                  over to_date as games_20min,
        sum(case when minutes >= 15 and minutes < 20 then 1 else 0 end) over to_date as games_15_20min,
        sum(minutes)                                                    over to_date as minutes,
        sum(pts)                                                        over to_date as pts,
        sum(fga)                                                        over to_date as fga,
        sum(fta)                                                        over to_date as fta,
        sum(game_score)                                                 over to_date as game_score_total
    from played
    window to_date as (partition by season, player_id order by game_date
                       rows between unbounded preceding and current row)
),

-- every game date of the season x every player who played in that season
spine as (
    select d.season, d.as_of_date, p.player_id
    from (select distinct season, as_of_date from {{ ref('mart_standings_history') }}) d
    join (select distinct season, player_id from played) p
        on p.season = d.season
),

carried as (
    select
        s.season,
        s.as_of_date,
        s.player_id,
        r.game_date is not null                          as played_on_date,
        last_value(r.team_id, true)          over carry  as team_id,
        last_value(r.games_played, true)     over carry  as games_played,
        last_value(r.games_20min, true)      over carry  as games_20min,
        last_value(r.games_15_20min, true)   over carry  as games_15_20min,
        last_value(r.minutes, true)          over carry  as minutes,
        last_value(r.pts, true)              over carry  as pts,
        last_value(r.fga, true)              over carry  as fga,
        last_value(r.fta, true)              over carry  as fta,
        last_value(r.game_score_total, true) over carry  as game_score_total
    from spine s
    left join running r
        on  r.season    = s.season
        and r.player_id = s.player_id
        and r.game_date = s.as_of_date
    window carry as (partition by s.season, s.player_id order by s.as_of_date
                     rows between unbounded preceding and current row)
),

eligible as (
    select
        *,
        -- the 65-game rule: games of 20+ minutes, plus up to 2 of 15 to 20
        games_20min + least(games_15_20min, 2) as mvp_eligible_games
    from carried
    where games_played is not null  -- drops dates before the player's first game
)

select
    e.season,
    e.as_of_date,
    e.player_id,
    p.player_name,
    e.team_id,
    h.team_abbr,
    e.played_on_date,
    e.games_played,
    e.mvp_eligible_games,
    h.games                                                   as team_games,
    e.mvp_eligible_games + (82 - h.games) >= 65               as can_reach_65,
    round(e.minutes / e.games_played, 1)                      as avg_minutes,
    round(e.pts / e.games_played, 1)                          as avg_pts,
    round(e.game_score_total / e.games_played, 1)             as avg_game_score,
    round(e.pts / nullif(2 * (e.fga + 0.44 * e.fta), 0), 3)   as ts_pct,
    h.win_pct                                                 as team_win_pct,
    -- the parts
    e.minutes,
    e.pts,
    e.fga,
    e.fta,
    e.game_score_total
from eligible e
join {{ ref('mart_standings_history') }} h
    on  h.season     = e.season
    and h.as_of_date = e.as_of_date
    and h.team_id    = e.team_id
join {{ ref('dim_player') }} p
    on p.player_id = e.player_id
