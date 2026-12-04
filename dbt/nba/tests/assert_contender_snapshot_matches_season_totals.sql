-- On each season's last date, the snapshot's net rating must equal the
-- season's net rating computed straight from fct_team_game. Each row returned
-- is a team where the carry-forward lost or double-counted games.

with season_totals as (
    select
        season,
        team_id,
        round(100 * (sum(pts) / sum(possessions) - sum(opp_pts) / sum(opp_possessions)), 1)
            as net_rating
    from {{ ref('fct_team_game') }}
    where is_regular_season
    group by season, team_id
),

last_snapshot as (
    select season, team_id, net_rating
    from {{ ref('mart_contender_snapshot') }}
    qualify as_of_date = max(as_of_date) over (partition by season)
)

select
    t.season,
    t.team_id,
    t.net_rating as fact_net_rating,
    s.net_rating as snapshot_net_rating
from season_totals t
left join last_snapshot s
    on  s.season  = t.season
    and s.team_id = t.team_id
where s.net_rating is null
   or s.net_rating <> t.net_rating
