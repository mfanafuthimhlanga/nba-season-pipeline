-- Team features as they stood after each date, with the outcome attached:
-- one row per team per date on which any regular-season game was played.
--
-- Point in time: every feature on as_of_date D uses only games on or before D.
-- The label_ columns are the season's outcome (null for the season in
-- progress). They are for scoring a forecast, never for making one.

with team_games as (
    select season, team_id, game_date, pts, opp_pts, possessions, opp_possessions
    from {{ ref('fct_team_game') }}
    where is_regular_season
),

-- running sums per team, one row per game it played
running as (
    select
        season,
        team_id,
        game_date,
        sum(pts)             over to_date as pts,
        sum(opp_pts)         over to_date as opp_pts,
        sum(possessions)     over to_date as poss,
        sum(opp_possessions) over to_date as opp_poss,
        sum(pts)             over last10  as l10_pts,
        sum(opp_pts)         over last10  as l10_opp_pts,
        sum(possessions)     over last10  as l10_poss,
        sum(opp_possessions) over last10  as l10_opp_poss
    from team_games
    window
        to_date as (partition by season, team_id order by game_date
                    rows between unbounded preceding and current row),
        last10  as (partition by season, team_id order by game_date
                    rows between 9 preceding and current row)
),

-- mart_standings_history is already the spine (every team on every game
-- date), so carry the sums forward on nights a team did not play
carried as (
    select
        h.season,
        h.as_of_date,
        h.team_id,
        h.team_abbr,
        h.conference,
        h.games,
        h.wins,
        h.losses,
        h.win_pct,
        h.conference_rank,
        h.games_behind,
        last_value(r.pts, true)          over carry as pts,
        last_value(r.opp_pts, true)      over carry as opp_pts,
        last_value(r.poss, true)         over carry as poss,
        last_value(r.opp_poss, true)     over carry as opp_poss,
        last_value(r.l10_pts, true)      over carry as l10_pts,
        last_value(r.l10_opp_pts, true)  over carry as l10_opp_pts,
        last_value(r.l10_poss, true)     over carry as l10_poss,
        last_value(r.l10_opp_poss, true) over carry as l10_opp_poss
    from {{ ref('mart_standings_history') }} h
    left join running r
        on  r.season    = h.season
        and r.team_id   = h.team_id
        and r.game_date = h.as_of_date
    window carry as (partition by h.season, h.team_id order by h.as_of_date
                     rows between unbounded preceding and current row)
),

rated as (
    select
        *,
        -- ratio of sums, weighted by possessions: not an average of game ratings
        round(100 * (pts / nullif(poss, 0) - opp_pts / nullif(opp_poss, 0)), 1)
            as net_rating,
        round(100 * (l10_pts / nullif(l10_poss, 0) - l10_opp_pts / nullif(l10_opp_poss, 0)), 1)
            as last10_net_rating
    from carried
)

select
    r.season,
    r.as_of_date,
    r.team_id,
    r.team_abbr,
    r.conference,
    r.games,
    r.wins,
    r.losses,
    r.win_pct,
    r.conference_rank,
    r.games_behind,
    r.net_rating,
    r.last10_net_rating,
    rank() over (partition by r.season, r.as_of_date, r.conference
                 order by r.net_rating desc nulls last)  as net_rating_conf_rank,
    -- the parts, so a tool can re-aggregate without averaging ratios
    r.pts,
    r.opp_pts,
    r.poss,
    r.opp_poss,
    -- outcome (null while the season is in progress)
    o.reached_conf_finals as label_reached_conf_finals,
    o.reached_finals      as label_reached_finals,
    o.champion            as label_champion
from rated r
left join {{ ref('playoff_outcomes') }} o
    on  o.season  = r.season
    and o.team_id = r.team_id
