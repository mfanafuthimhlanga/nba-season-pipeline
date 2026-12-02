-- a backfill will now load old scoreboards last to support many seasons

with latest_scoreboard as (
    select payload
    from {{ source('bronze', 'scoreboard') }}
    qualify row_number() over (order by game_date desc, ingested_at desc) = 1
),

calendar as (
    select
        explode(
            from_json(get_json_object(payload, '$.leagues[0].calendar'), 'array<string>')
        ) as calendar_entry
    from latest_scoreboard
)

select distinct
    to_date(left(calendar_entry, 10)) as game_date
from calendar
