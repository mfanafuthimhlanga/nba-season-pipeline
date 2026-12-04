with days as (
    {{ dbt.date_spine(
        datepart='day',
        start_date="cast('2021-10-01' as date)",
        end_date="cast('2027-07-01' as date)"
    ) }}
)

select 
    cast(date_day as date) as date_day,
    -- seasone by its ending year, as ESPN numbers it: 2027 = 2026-27
    case when month(date_day) >= 7 then year(date_day) + 1
        else year(date_day) end as season
from days