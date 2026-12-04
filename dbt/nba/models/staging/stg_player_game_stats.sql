select
    game_id,
    team_id,
    player_id,
    player_name,
    position,
    starter,
    -- ESPN sometimes lists a player with no minutes and not flagged DNP (532
    -- rows by 2026-12, none with any stat). Count them as did not play, or they
    -- add a game to games_played; one put a player on two teams on 2026-11-25.
    did_not_play or minutes is null as did_not_play,
    ejected,
    minutes,
    pts,
    fgm,
    fga,
    fg3m,
    fg3a,
    ftm,
    fta,
    reb,
    oreb,
    dreb,
    ast,
    tov,
    stl,
    blk,
    pf,
    plus_minus

from {{ source('silver', 'player_game_stats') }}
-- ESPN lists some players with no athlete id or name, only a short name
-- (38 CHI rows in 2025-26, "Olbrich"). None of them has minutes or any stat,
-- and without an id they can join to nothing. See docs/issues.md, issue 44.
where player_id is not null
