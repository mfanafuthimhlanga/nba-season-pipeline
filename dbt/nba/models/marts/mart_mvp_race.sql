-- The MVP race after each date: one row per player in the pool per date.
--
-- Pool: averages enough minutes, and can still reach 65 eligible games (from
-- the season the rule began). Each input is a z-score against the pool on the
-- same date, so the index measures a player against that night's field.
-- The weights are a versioned definition in dbt_project.yml (mvp_index_v1_weights).

{% set w = var('mvp_index_v1_weights') %}

with pool as (
    select *
    from {{ ref('mart_player_season_history') }}
    where avg_minutes >= {{ var('mvp_pool_min_minutes') }}
      and (can_reach_65 or season < {{ var('mvp_65_game_rule_from_season') }})
),

scored as (
    select
        *,
        (avg_game_score - avg(avg_game_score) over d) / nullif(stddev_samp(avg_game_score) over d, 0) as z_game_score,
        (ts_pct         - avg(ts_pct)         over d) / nullif(stddev_samp(ts_pct)         over d, 0) as z_ts_pct,
        (team_win_pct   - avg(team_win_pct)   over d) / nullif(stddev_samp(team_win_pct)   over d, 0) as z_team_win_pct
    from pool
    window d as (partition by season, as_of_date)
),

indexed as (
    select
        *,
        round(
            {{ w.production }} * z_game_score
          + {{ w.efficiency }} * z_ts_pct
          + {{ w.team }}       * z_team_win_pct, 3) as mvp_index_v1
    from scored
),

voted_seasons as (
    select distinct season from {{ ref('mvp_votes') }}
)

select
    i.season,
    i.as_of_date,
    i.player_id,
    i.player_name,
    i.team_abbr,
    i.games_played,
    i.mvp_eligible_games,
    i.can_reach_65,
    i.avg_minutes,
    i.avg_game_score,
    i.ts_pct,
    i.team_win_pct,
    round(i.z_game_score, 3)   as z_game_score,
    round(i.z_ts_pct, 3)       as z_ts_pct,
    round(i.z_team_win_pct, 3) as z_team_win_pct,
    i.mvp_index_v1,
    rank() over (partition by i.season, i.as_of_date order by i.mvp_index_v1 desc) as mvp_rank,
    -- outcome: 0 for a player without votes in a season that has votes,
    -- null for a season without votes (the one in progress)
    case when vs.season is not null then coalesce(v.award_share, 0) end        as label_award_share,
    case when vs.season is not null then coalesce(v.vote_rank = 1, false) end  as label_won_mvp
from indexed i
left join voted_seasons vs
    on vs.season = i.season
left join {{ ref('mvp_votes') }} v
    on  v.season    = i.season
    and v.player_id = i.player_id
