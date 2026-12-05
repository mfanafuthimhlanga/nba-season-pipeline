-- Backtest: at the same point of each finished season, which ranking named
-- more of the four conference finalists in its top 2 per conference?
--   hits_net_rating: rank by net rating (the north star)
--   hits_win_pct:    rank by the standings
-- Net rating earns its place only if it beats the standings here.
-- Change at_games to test earlier or later checkpoints.

{% set at_games = 41 %}

with checkpoint as (
    -- the first date on which every team had played at_games games
    select season, min(as_of_date) as as_of_date
    from (
        select season, as_of_date, min(games) as min_games
        from {{ ref('mart_contender_snapshot') }}
        group by season, as_of_date
    )
    where min_games >= {{ at_games }}
    group by season
),

snap as (
    select s.*
    from {{ ref('mart_contender_snapshot') }} s
    join checkpoint c
        on  c.season     = s.season
        and c.as_of_date = s.as_of_date
    where s.label_reached_conf_finals is not null
)

select
    season,
    min(as_of_date)                                                                         as checkpoint_date,
    sum(case when net_rating_conf_rank <= 2 and label_reached_conf_finals then 1 else 0 end) as hits_net_rating,
    sum(case when conference_rank      <= 2 and label_reached_conf_finals then 1 else 0 end) as hits_win_pct
from snap
group by season
order by season
