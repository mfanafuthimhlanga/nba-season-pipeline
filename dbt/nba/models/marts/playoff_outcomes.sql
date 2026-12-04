with series as (
    select
        season,
        team_id,
        opponent_team_id,
        count(*)                              as games,
        sum(case when won then 1 else 0 end)  as wins
    from {{ ref('fct_team_game') }}
    where season_type = 3
    group by season, team_id, opponent_team_id
    having count(*) >= 4
),

by_team as (
    select
        season,
        team_id,
        count(*)                                  as series_played,
        sum(case when wins = 4 then 1 else 0 end) as series_won
    from series
    group by season, team_id
),

-- only seasons whose champion is decided
finished as (
    select season
    from by_team
    group by season
    having max(series_won) = 4
),

final_standings as (
    select
        season,
        team_id,
        team_abbr,
        conference,
        conference_rank as final_conference_rank,
        win_pct         as final_win_pct
    from {{ ref('mart_standings_history') }}
    qualify as_of_date = max(as_of_date) over (partition by season)
)

select
    s.season,
    s.team_id,
    s.team_abbr,
    s.conference,
    s.final_conference_rank,
    s.final_win_pct,
    b.team_id is not null              as made_playoffs,
    coalesce(b.series_won, 0)          as series_won,
    coalesce(b.series_won, 0) >= 2     as reached_conf_finals,
    coalesce(b.series_won, 0) >= 3     as reached_finals,
    coalesce(b.series_won, 0) = 4      as champion
from final_standings s
join finished f
    on f.season = s.season
left join by_team b
    on  b.season  = s.season
    and b.team_id = s.team_id