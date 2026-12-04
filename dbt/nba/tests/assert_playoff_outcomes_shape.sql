-- Every finished postseason has 16 teams, 2 conference finalists per
-- conference, 2 finalists and 1 champion. Each row returned is a season that
-- does not. 20 teams usually means play-in games were counted as a series.

select
    season,
    sum(case when made_playoffs then 1 else 0 end)                                   as playoff_teams,
    sum(case when reached_conf_finals and conference = 'East' then 1 else 0 end)     as east_finalists,
    sum(case when reached_conf_finals and conference = 'West' then 1 else 0 end)     as west_finalists,
    sum(case when reached_finals then 1 else 0 end)                                  as finalists,
    sum(case when champion then 1 else 0 end)                                        as champions
from {{ ref('playoff_outcomes') }}
group by season
having playoff_teams <> 16
    or east_finalists <> 2
    or west_finalists <> 2
    or finalists <> 2
    or champions <> 1
