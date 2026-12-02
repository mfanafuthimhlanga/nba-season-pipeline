-- Built from fct_player_game, not staging, so a player's latest team is an NBA
-- team: the All-Star Game and exhibition games never reach the fact.
select
    player_id,
    player_name,
    position,
    team_id   as current_team_id,
    game_date as last_game_date
from {{ ref('fct_player_game') }} 
qualify row_number() over (partition by player_id order by game_date desc) = 1