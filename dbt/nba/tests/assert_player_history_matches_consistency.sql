-- On the latest date, mart_player_season_history must agree with
-- mart_player_consistency for every player in it: games, average game score
-- and true shooting. Each row returned is a player where they disagree.

with latest as (
    select *
    from {{ ref('mart_player_season_history') }}
    qualify season = max(season) over ()
        and as_of_date = max(as_of_date) over (partition by season)
)

select
    c.player_id,
    c.games_played   as consistency_games,  h.games_played   as history_games,
    c.avg_game_score as consistency_gmsc,   h.avg_game_score as history_gmsc,
    c.season_ts_pct  as consistency_ts,     h.ts_pct         as history_ts
from {{ ref('mart_player_consistency') }} c
left join latest h
    on h.player_id = c.player_id
where h.player_id is null
   or h.games_played   <> c.games_played
   or h.avg_game_score <> c.avg_game_score
   or h.ts_pct         <> c.season_ts_pct
