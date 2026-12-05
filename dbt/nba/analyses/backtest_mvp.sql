-- Backtest: at the same point of each finished season, where did the
-- eventual MVP rank on mvp_index_v1, and how well did the index order the
-- players who got votes? (Spearman: the correlation of the two rankings.)
-- A vote-getter outside the pool at the checkpoint drops out: count them.

{% set at_games = 41 %}

with checkpoint as (
    select season, min(as_of_date) as as_of_date
    from (
        select season, as_of_date, min(games) as min_games
        from {{ ref('mart_standings_history') }}
        group by season, as_of_date
    )
    where min_games >= {{ at_games }}
    group by season
),

race as (
    select r.*
    from {{ ref('mart_mvp_race') }} r
    join checkpoint c
        on  c.season     = r.season
        and c.as_of_date = r.as_of_date
    where r.label_award_share is not null
),

voted as (
    select
        *,
        rank() over (partition by season order by label_award_share desc) as share_rank,
        rank() over (partition by season order by mvp_index_v1 desc)      as index_rank_among_voted
    from race
    where label_award_share > 0
)

select
    season,
    max(case when label_won_mvp then mvp_rank end)          as winner_rank_in_pool,
    count(*)                                                as vote_getters_in_pool,
    round(corr(index_rank_among_voted, share_rank), 2)      as spearman
from voted
group by season
order by season
