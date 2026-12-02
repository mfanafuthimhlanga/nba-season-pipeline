# Power BI on `nba.gold`: a step-by-step guide

This guide builds a Power BI report on the gold tables, from installing Power
BI Desktop to a checked, refreshable report. It assumes you have never used
Power BI: every action says where to click. Each step ends with **Remember**
notes: the idea behind the step and why it matters. They are collected at the
end as a checklist to revise from.

Menu names can move slightly between Power BI versions. If a button is not
where the guide says, use the search box at the top of the Power BI window
(it finds ribbon commands by name).

**What you build**

| Page | Built from | Question it answers |
|---|---|---|
| Standings | `mart_team_form` | Who is where, and who is hot? |
| Season trend | `mart_standings_history` | How did each team's record move over the season? |
| Team explorer | `fct_team_game` + `dim_team` + a calendar, with DAX measures | Any team, any date range: record, net rating, pace, home vs away |
| Leaders | `mart_daily_leaders` | Best performances on a given night |
| Players | `mart_player_consistency` | Who scores a lot, and who scores reliably? |

**Before you start**

- Windows (Power BI Desktop is Windows-only).
- The `nba_daily` job has run, so `nba.gold` has data.
- A SQL warehouse in the workspace (the one dbt and the heartbeat alert use).

---

## 0. Find your way around Power BI Desktop

You will use these parts of the window in every step. Learn their names once.

- **Ribbon**: the tabs across the top: **File**, **Home**, **Insert**,
  **Modeling**, **View**, **Help**. Extra tabs appear when something is
  selected: **Table tools** (a table is selected), **Column tools** (a column
  is selected), **Measure tools** (a measure is selected).
- **View bar**: the column of icons down the **left edge**. Hover over each to
  see its name.
  - **Report view** (bar-chart icon): the canvas where you build pages.
  - **Table view** (grid icon): the rows of one table, like a spreadsheet.
  - **Model view** (three linked boxes icon): every table as a box, with the
    relationships between them as lines.
- **Data pane**: on the **right**, lists every table. Click the arrow next to
  a table name to see its columns and measures. If it is hidden: **View →
  Data**.
- **Visualizations pane**: on the right in Report view, next to the Data
  pane. The top half is a grid of visual icons (table, bar chart, line chart,
  slicer…). Below it are the **field wells**: boxes such as **Columns**,
  **X-axis**, **Y-axis**, **Legend**, **Values**, where you drop columns to
  build the selected visual. The paintbrush icon (**Format visual**) changes
  how it looks. If hidden: **View → Visualizations**.
- **Filters pane**: on the right in Report view, with three sections:
  *Filters on this visual*, *Filters on this page*, *Filters on all pages*.
  If hidden: **View → Filters**.
- **Page tabs**: along the **bottom** of the canvas. The **+** adds a page;
  double-click a tab to rename it.

Two moves you will repeat:

- **Add a column to a visual**: select the visual on the canvas, then drag the
  column from the Data pane into a field well (or tick its checkbox, and Power
  BI picks a well).
- **Change how a field in a visual is aggregated**: in the field well, click
  the small **down arrow** on the field's name. The menu offers **Sum**,
  **Average**, **Maximum**, **Don't summarize** and others.

---

## 1. Install Power BI Desktop

1. Open the **Microsoft Store** app (Start menu → type `Store`).
2. Search for `Power BI Desktop`, open it, click **Get** (or **Install**).
3. When it finishes, click **Open**. Close the sign-in pop-up if one appears;
   you do not need an account for this guide.

The Store version updates itself every month; the download from the website
does not.

> **Remember: Desktop and the Service are different products.** Desktop builds
> reports on your laptop, free. The Service (app.powerbi.com) hosts and shares
> them, and needs a work account and usually a Pro licence.
> **Why:** it decides how you show the work. Without the Service, the portfolio
> is screenshots, a short screen recording and a write-up of the model.

## 2. Collect the warehouse connection details

1. In Databricks, click **SQL Warehouses** in the left sidebar.
2. Click your warehouse's name.
3. Open the **Connection details** tab.
4. Copy two values into a note on your laptop (not into the repo):
   - **Server hostname**: `<workspace>.cloud.databricks.com`
   - **HTTP path**: `/sql/1.0/warehouses/<warehouse-id>`

> **Remember: Power BI talks to the SQL warehouse, not to the job or a cluster.**
> The warehouse is the compute that runs Power BI's queries; the tables live in
> Unity Catalog under `nba.gold`.
> **Why:** the warehouse costs money while it runs. Every refresh starts it, and
> it stops itself after its auto-stop time.

> **Remember: the hostname and HTTP path are not secrets like a token, but they
> stay out of this repository.** The repo is public, and the job export already
> uses placeholders for them.
> **Why:** they tell a stranger exactly which workspace and warehouse to aim at.

## 3. Create a token for Power BI

1. In Databricks, click your **user icon** (top right) → **Settings**.
2. Under **User**, click **Developer**.
3. Next to **Access tokens**, click **Manage** → **Generate new token**.
4. **Comment**: `powerbi`. **Lifetime (days)**: `90`. Click **Generate**.
5. Copy the token now; Databricks shows it only once. Keep it in your note
   until step 5, then delete it from the note.

> **Remember: one token per tool.** dbt has its own token in
> `~/.dbt/profiles.yml`; Power BI gets a separate one.
> **Why:** if one leaks or expires, you revoke or renew it without breaking the
> other. The comment tells you which token is which when you clean up.

Power BI stores the token in its own settings on your laptop (**File →
Options and settings → Data source settings**), not in the `.pbix` file.

## 4. Set the data-load options before loading anything

1. Open Power BI Desktop and click **Blank report** (or close the start
   screen).
2. Click **File** (top left) → **Options and settings** → **Options**.
3. In the left list of the Options window, under **CURRENT FILE**, click
   **Data Load**.
4. Under **Relationships**, untick both:
   - **Import relationships from data sources on first load**
   - **Autodetect new relationships after data is loaded**
5. Leave **Type detection** as it is.
6. Optional: to make these the defaults for future reports too, click
   **Data Load** under **GLOBAL** in the same left list and untick the same
   two boxes there.
7. Click **OK**.

These settings belong to this file. Save it now so they stick: **File → Save
as** → choose a folder **outside the repository** → name it `nba.pbix`.

> **Remember: you design the relationships yourself (step 9).**
> **Why:** autodetect matches columns by name. Most gold tables have a
> `team_id`, so it would join the marts to the facts and to each other,
> including relationships that filter the wrong way or make the model
> ambiguous. Removing wrong relationships is harder than adding right ones.
>
> The import option copies foreign keys declared in Unity Catalog. The dbt
> models declare none, so it would add nothing today; unticking it means every
> relationship in the model is one you made in step 9. If the models ever
> declare `primary_key` / `foreign_key` constraints, ticking it is reasonable:
> the relationships would then come from code in Git.

> **Remember: structured sources bring their own types.** Type detection
> guesses types from the first rows of files (CSV, Excel). A Databricks table
> already has a type for every column in Unity Catalog, and Power BI uses
> those, so the setting does nothing here.
> **Why:** if a column arrives with the wrong type (a date as text), the fix
> belongs in the dbt model that wrote it, not in a Power Query type step.
> Step 7 checks the mapping: `date` → Date, `timestamp` → Date/Time,
> `boolean` → True/False, `int`/`bigint` → Whole number,
> `double`/`decimal` → Decimal number.

## 5. Connect to Databricks in Import mode

1. On the **Home** tab, click the small **down arrow** under **Get data**,
   then **More…** at the bottom of the list. (Clicking the **Get data**
   button itself opens a shorter page whose search misses some connectors.)
2. In the **Get Data** window, type `databricks` in the search box (top left).
3. Click **Databricks** → **Connect**. (**Azure Databricks** is for workspaces
   on `azuredatabricks.net`; yours is on `cloud.databricks.com`.)
4. Fill in:
   - **Server Hostname**: from step 2.
   - **HTTP Path**: from step 2.
   - Expand **Advanced options** if it is there and set **Catalog** to `nba`.
   - **Data Connectivity mode**: click **Import**.
5. Click **OK**.
6. In the sign-in window, click **Personal Access Token** on the left, paste
   the token from step 3, click **Connect**.

**If `databricks` finds nothing:** Power BI downloads the Databricks
connector after it is installed, into
`C:\Users\<you>\Microsoft\Power BI Desktop Store App\CertifiedExtensions\`.
If that folder is empty, the download failed. Close Power BI completely (also
end any `PBIDesktop` process in Task Manager), make sure you are online with
no VPN or proxy in the way, open Power BI again, wait a minute on the start
screen, and check that `Databricks.pqx` appeared. If it still does not, check
**File → Options and settings → Options → GLOBAL → Security → Data
Extensions** allows Microsoft-certified extensions, or reinstall from the
Store while online.

> **Remember: Import vs DirectQuery.**
> - **Import** copies the data into the report file. Visuals are fast and the
>   warehouse runs only during a refresh. The report shows the data as of the
>   last refresh.
> - **DirectQuery** sends a query to the warehouse every time someone clicks.
>   The data is always current, but every click costs warehouse time and is
>   slower, and some DAX does not work.
>
> **Why Import here:** gold changes once a day at about 09:05 UTC and is small
> (hundreds of team-games), so a daily refresh loses nothing and the warehouse
> stays off while you build. DirectQuery suits data that is large or changes
> minute by minute.

## 6. Pick the gold tables, and load them without transforming

The **Navigator** window opens after you connect.

1. On its left, click the arrow next to `nba`, then the arrow next to `gold`.
   (If the warehouse was stopped, the list takes up to a minute to appear.)
2. Tick these tables. Clicking a table's name shows a preview on the right;
   only the checkbox selects it.
   - `dim_team`, `dim_player`
   - `fct_team_game`, `fct_player_game`
   - `mart_team_form`, `mart_standings_history`, `mart_daily_leaders`,
     `mart_player_consistency`, `mart_home_away`, `mart_back_to_back_impact`
3. Click **Load** (bottom right), not **Transform Data**.
4. Wait for the **Load** progress window to finish. The tables appear in the
   **Data** pane on the right.
5. Save: **File → Save** (or Ctrl+S).

> **Remember: only `nba.gold`.** `nba.staging` and `nba.intermediate` are
> internal views; the README says so. The `dev_` schemas (issue #31) are your
> laptop's experiments.
> **Why:** gold is the contract: documented, tested, and stable when the
> internals change.

> **Remember: keep Power Query thin; transformations belong in dbt.**
> **Why:** logic in dbt is in Git, reviewed in a PR and covered by tests that
> run every day. Logic in Power Query lives in one report file, untested, and
> the next dashboard would have to copy it. If you need a new column, add it to
> a dbt model.

## 7. Check data types, set summarization, hide keys

### 7a. Check the types (look, do not change)

1. Click **Table view** in the view bar on the left (grid icon).
2. In the **Data** pane on the right, click a table name, for example
   `fct_player_game`. Its rows fill the middle of the screen.
3. Click a column's header in the grid, for example `did_not_play`. The
   **Column tools** tab opens in the ribbon.
4. Read the **Data type** box in the **Structure** group of Column tools.
5. Check:
   - `game_date`, `as_of_date`, `last_game_date` → **Date**
   - `is_*`, `won`, `starter`, `did_not_play`, `ejected` → **True/False**
   - every `*_id` column → **Text** (they are `STRING` in silver)

They should already be right: the types were set in silver
(`src/setup/00_setup.sql`) and carried through dbt. If one is wrong, fix the
dbt model, not Power BI.

### 7b. Turn off summarization on numbers that are not quantities

Do this for each of: `season` (in `fct_team_game`, `fct_player_game` and
`mart_standings_history`), `conference_rank` (in `mart_team_form` and
`mart_standings_history`), `daily_rank` (`mart_daily_leaders`),
`overtime_periods` and `rest_days` (`fct_team_game`).

1. Still in **Table view**, click the table in the **Data** pane.
2. Click the column's header in the grid.
3. In the **Column tools** tab, find **Summarization** (in the
   **Properties** group). Open its dropdown and choose **Don't summarize**.

The column's icon in the Data pane changes from a **Σ** to a plain icon. A Σ
means "Power BI will add this up"; it should remain only on real quantities
such as `pts` or `wins`.

### 7c. Hide the key columns

1. Click **Model view** in the view bar (three linked boxes icon).
2. In a table's box, right-click a `*_id` column (for example `team_id`) →
   **Hide in report view**. It turns grey with a crossed-out eye icon.
3. Repeat for every `*_id` column in every table. To hide several at once in
   one table, hold **Ctrl**, click each, then right-click one of them.

> **Remember: types are decided once, upstream.**
> **Why:** a type set in silver flows through dbt and Unity Catalog to every
> tool that reads gold. A type changed in Power BI fixes one report and hides
> the problem from every other consumer.

> **Remember: Power BI sums every number by default.**
> **Why:** drag `season` into a table and it shows the season year times the
> number of rows. A number that is a rank or a year is not a quantity. Turning
> off summarization stops nonsense totals. The IDs are text, so they are never
> summed.

> **Remember: hide the keys, keep the names.**
> **Why:** report builders should pick `team_name`, not `team_id`. The keys
> still do their job in the relationships while hidden.

## 8. Add a calendar table

### 8a. Create it

1. Click **Table view** in the view bar.
2. On the **Table tools** tab (or **Modeling** tab), click **New table**. A
   formula bar opens above the grid with `Table =`.
3. Replace that text with the formula below and press **Enter**.

```dax
Calendar =
ADDCOLUMNS (
    CALENDAR ( MIN ( fct_team_game[game_date] ), MAX ( fct_team_game[game_date] ) ),
    "Month", FORMAT ( [Date], "mmm yyyy" ),
    "Month Number", YEAR ( [Date] ) * 100 + MONTH ( [Date] ),
    "Weekday", FORMAT ( [Date], "ddd" ),
    "Weekday Number", WEEKDAY ( [Date], 2 )
)
```

A `Calendar` table appears in the Data pane with one row per day.

### 8b. Mark it as the date table

1. In the **Data** pane, click `Calendar`.
2. On the **Table tools** tab, click **Mark as date table**.
3. In the window that opens, switch **Mark as a date table** on and choose
   **Date** as the date column. Click **Save** (or **OK**).

### 8c. Make months and weekdays sort in order

1. In the grid, click the `Month` column header.
2. On the **Column tools** tab, click **Sort by column** → **Month Number**.
3. Click the `Weekday` column header → **Sort by column** → **Weekday Number**.
4. Click the `Month Number` header → **Summarization** → **Don't summarize**.
   Do the same for `Weekday Number`.

Without step 8c, a chart lists months alphabetically (Apr, Dec, Feb…).

> **Remember: one date table, related to every fact.**
> **Why:** a date slicer built from `Calendar` filters the team facts and the
> player facts together. Marking it as the date table makes the time functions
> (`DATESBETWEEN`, running totals) work and turns off Power BI's hidden
> auto-date tables.

## 9. Build the star schema

### 9a. Arrange the boxes

1. Click **Model view** in the view bar.
2. Drag the boxes into a star: `fct_team_game` and `fct_player_game` in the
   middle; `Calendar`, `dim_team` and `dim_player` around them; the `mart_*`
   boxes off to one side, where they will stay unconnected.

### 9b. Create each relationship

The relationships to create. In Power BI's window the **first** table is the
many side when the cardinality is **Many to one**, so the fact always goes
first:

| First table: many side (fact) | Second table: one side (dimension) | Active |
|---|---|---|
| `fct_team_game[game_date]` | `Calendar[Date]` | yes |
| `fct_player_game[game_date]` | `Calendar[Date]` | yes |
| `fct_team_game[team_id]` | `dim_team[team_id]` | yes |
| `fct_player_game[team_id]` | `dim_team[team_id]` | yes |
| `fct_player_game[player_id]` | `dim_player[player_id]` | yes |
| `fct_team_game[opponent_team_id]` | `dim_team[team_id]` | **no** (see below) |

For each row:

1. On the **Home** tab, click **Manage relationships** → **New relationship**
   (or **+ New**).
2. In the **first** dropdown (labelled **From table** in newer versions),
   choose the **fact** (e.g. `fct_team_game`), then click its column (e.g.
   `game_date`) in the preview so it is highlighted.
3. In the **second** dropdown (**To table**), choose the **dimension** (e.g.
   `Calendar`) and click its column (e.g. `Date`).
4. Check the settings below them:
   - **Cardinality**: **Many to one (\*:1)**
   - **Cross filter direction**: **Single**
   - **Make this relationship active**: ticked, except for
     `opponent_team_id`, where you untick it.
5. Click **Save** (or **OK**).

If Power BI refuses with *"…contains duplicate value… not allowed for a many
to one relationship"*, the two tables are the wrong way round: the fact is in
the second slot, where every value must be unique. Swap them, or keep the
order and choose **One to many (1:\*)**; it is the same relationship.

You can also drag a column from one box onto the matching column in another
box; Power BI opens the same window. Check the same three settings.

### 9c. Check the model

- Each active relationship is a solid line, with **1** at the dimension end
  and **\*** at the fact end, and a single arrow pointing at the fact.
- The `opponent_team_id` line is **dashed** (inactive). That is correct.
- No line touches a `mart_*` box. If one does (left from autodetect),
  right-click the line → **Delete**.

To fix a relationship later, double-click its line.

> **Remember: star schema. Dimensions describe, facts measure.** `dim_team`
> and `dim_player` hold names and attributes; the facts hold one row per
> event with numbers. Filters flow from the dimension (one) to the fact (many).
> **Why:** this is the shape Power BI is built for, the shape dbt already gave
> you (`fct_` / `dim_`), and a question you will be asked in interviews.

> **Remember: Single direction unless you have a reason.**
> **Why:** "Both" lets filters flow back up from facts to dimensions. With two
> facts sharing two dimensions that creates more than one path between tables,
> which Power BI either refuses as ambiguous or resolves in ways that are hard
> to predict.

> **Remember: a role-playing dimension.** `fct_team_game` points at
> `dim_team` twice: the team and its opponent. Only one relationship between
> two tables can be active, so the opponent one is dashed (inactive) and used
> on purpose in a measure with `USERELATIONSHIP` (step 10).

> **Remember: marts are already aggregated, so they stand alone.**
> `mart_team_form` is one row per team for the whole season; a date slicer
> cannot filter it, because the dates were aggregated away in dbt. Use marts
> for the fixed views they were built for, and the facts with measures when
> the user should choose the dates.
> **Why:** relating a season-level mart to the calendar would suggest a filter
> that does nothing, which is worse than no filter.

## 10. Write the measures

### 10a. A table to hold them

1. On the **Home** tab, click **Enter data**.
2. Leave the grid as it is. At the bottom, set **Name** to `_Measures`.
   Click **Load**.

### 10b. Create each measure

For each measure below:

1. In the **Data** pane, **right-click `_Measures`** → **New measure**. A
   formula bar opens at the top with `Measure =`.
2. Select all the text in the formula bar (Ctrl+A) and paste **one** measure:
   the lines between its ```` ```dax ```` and ```` ``` ```` markers, not the
   markers themselves. Press **Enter** (or click the **✓** at the left of the
   formula bar). Create the measures top to bottom: later ones use earlier
   ones (`Wins` uses `[Games]`).
3. The measure appears under `_Measures` with a calculator icon.

```dax
Games = COUNTROWS ( fct_team_game )
```
```dax
Wins = CALCULATE ( [Games], fct_team_game[won] = TRUE () )
```
```dax
Losses = [Games] - [Wins]
```
```dax
Win % = DIVIDE ( [Wins], [Games] )
```
```dax
Net Rating = AVERAGE ( fct_team_game[net_rtg] )
```
```dax
Pace = AVERAGE ( fct_team_game[pace] )
```
```dax
Points per Game = AVERAGE ( fct_team_game[pts] )
```
```dax
Net Rating (possession weighted) =
DIVIDE ( SUM ( fct_team_game[pts] ), SUM ( fct_team_game[possessions] ) ) * 100
    - DIVIDE ( SUM ( fct_team_game[opp_pts] ), SUM ( fct_team_game[opp_possessions] ) ) * 100
```
```dax
Games vs Opponent =
CALCULATE (
    [Games],
    USERELATIONSHIP ( dim_team[team_id], fct_team_game[opponent_team_id] )
)
```
```dax
Player Games =
CALCULATE ( COUNTROWS ( fct_player_game ), fct_player_game[did_not_play] = FALSE () )
```
```dax
Player PPG = DIVIDE ( SUM ( fct_player_game[pts] ), [Player Games] )
```

A multi-line formula can be pasted as it is; press **Enter** only at the end
(Shift+Enter makes a new line while typing).

### 10c. Remove the placeholder column

In the **Data** pane, expand `_Measures`, right-click **Column1** →
**Delete from model** → **Yes**. `_Measures` moves to the top of the Data
pane with a calculator icon.

### 10d. Format the measures

The ribbon's **Measure tools** tab appears only in **Report view** and
**Table view**. In **Model view**, the same settings are in the **Properties**
pane instead. Use whichever view you are in:

- **Report or Table view:** in the **Data** pane, click `Win %`. The
  **Measure tools** tab opens; in its **Formatting** group, open the **Format**
  dropdown → **Percentage**, and set the decimal places box next to it to `1`.
- **Model view:** in the **Data** pane, click `Win %`. Open the **Properties**
  pane (the collapsed strip labelled **Properties** left of the Data pane;
  click its **«** arrow). Under **Formatting**, set **Format** to
  **Percentage** and **Decimal places** to `1`.

Then click `Net Rating` and set **Format** to **Decimal number**, decimal
places `1`. Do the same for `Pace`, `Points per Game`,
`Net Rating (possession weighted)` and `Player PPG`.

> **Remember: measures, not calculated columns, for anything you aggregate.**
> A measure is calculated when a visual asks, for whatever is filtered at that
> moment (the **filter context**: this team, these dates). A calculated column
> is calculated once per row at refresh and stored.
> **Why:** `Win %` has to be right for one team, one month and the whole
> league. Only a measure can do that; a column cannot.

> **Remember: `DIVIDE`, not `/`.**
> **Why:** `DIVIDE` returns blank instead of an error when the denominator is
> zero, such as a filter that leaves no games.

> **Remember: an average of ratios is not a ratio of sums.** `Net Rating`
> averages each game's net rating, which is what `mart_team_form` does, so the
> two can be checked against each other (step 11). The possession-weighted
> version divides season totals, so a high-possession game counts for more.
> Both are valid; they are different questions.
> **Why:** when two numbers that "should" match differ, this is usually the
> reason. Say which one a visual shows.

> **Remember: `CALCULATE` changes the filter context.** `Wins` is `Games` with
> one more filter (`won = TRUE`). `Games vs Opponent` is `Games` with the
> opponent relationship switched on.

## 11. Reconcile against the marts before building visuals

### 11a. Filter the facts to the current regular season, for every page

1. Click **Report view** in the view bar (bar-chart icon).
2. Open the **Filters** pane (right side; **View → Filters** if hidden).
3. In the **Data** pane, expand `fct_team_game`. Drag `is_regular_season`
   into the Filters pane, into the box **Add data fields here** under
   **Filters on all pages**.
4. In the filter card that appears, tick **True** only.
5. Drag `season` from `fct_team_game` into **Filters on all pages** too, and
   tick only the highest season number.
6. Repeat 3 to 5 with `is_regular_season` and `season` from
   `fct_player_game`.

### 11b. Build the comparison

1. Rename the first page: double-click its tab at the bottom (`Page 1`), type
   `Check`, press **Enter**.
2. Click an empty spot on the canvas. In the **Visualizations** pane, click
   the **Table** icon (a small grid). An empty table appears.
3. Drag into its **Columns** well, in this order: `dim_team[team_abbr]`,
   then from `_Measures`: `Games`, `Wins`, `Losses`, `Win %`, `Net Rating`.
4. Click an empty spot on the canvas again, click the **Table** icon again,
   and drag in from `mart_team_form`: `team_abbr`, `games`, `wins`,
   `losses`, `win_pct`, `season_net_rtg`.
5. On each table, click a `team_abbr` column header to sort both the same way.

Every team's numbers must match between the two tables. (`season_net_rtg` is
rounded to one decimal in dbt.) If they do not, check the filters in 11a and
the relationships in step 9 before anything else.

> **Remember: the facts hold every season type and season; the marts hold the
> current regular season only.** The facts include preseason and playoff
> games, and from October 2027 two seasons (issue #29).
> **Why:** without those filters the explorer's `Games` and the standings'
> `games` disagree, and a reader trusts neither.

> **Remember: reconcile BI to the tested source.** The marts are covered by
> dbt tests every morning; your measures are not.
> **Why:** a matching check is the only evidence your relationships, filters
> and DAX are right. This is the dashboard version of the pipeline's
> `assert_standings_history_matches_team_form` test.

## 12. Build the pages

For each page: click the **+** next to the page tabs at the bottom,
double-click the new tab and type its name. To start a new visual, always
click an **empty spot** on the canvas first; otherwise clicking a visual icon
changes the selected visual instead of adding one. Drag a visual's edges to
resize it.

### Standings (`mart_team_form`)

1. **Table**: Visualizations → **Table** icon. Drag into **Columns**:
   `conference_rank`, `team_name`, `wins`, `losses`, `win_pct`,
   `last10_wins`, `last10_losses`, `season_net_rtg`, `form_trend`.
   - If a number column shows a total row or looks summed, click the down
     arrow on it in the **Columns** well → **Don't summarize**.
   - Click the `conference_rank` header in the table to sort by it.
2. **Conference slicer**: click an empty spot → Visualizations → **Slicer**
   icon (a funnel over a list). Drag `conference` into **Field**. Then
   **Format visual** (paintbrush) → **Visual** → **Slicer settings** →
   **Options** → **Style: Tile** (or Dropdown); **Selection** → turn on
   **Single select**.
3. **Colour `form_trend`**: select the table, then open the colour rules
   by either route:
   - In the **Columns** well, click the down arrow on `form_trend` (it may
     read *Sum of form_trend*) → **Conditional formatting** → **Font color**.
   - Or **Format visual** (paintbrush) → **Visual** → **Cell elements** →
     **Series**: `form_trend` → switch **Font color** on → click **fx**.
     Set **Series** *first*: it starts on the first column
     (`conference_rank`), and the switch colours whichever column it shows.
     If the window opens on *conference_rank* with a Gradient, click
     **Cancel**, switch Font color off, pick `form_trend` in **Series**,
     then switch it on again.
   - If the down arrow does not show, widen the Visualizations pane and
     hover over the field, or type `font color` in the Format pane's
     **Search** box.

   In the window:
   - **Format style**: **Rules** (it opens on **Gradient**; change it).
     **Apply to**: Values only. **Based on field**: `form_trend`,
     **Summarization**: Sum (one row per team, so Sum is the team's value).
   - Each rule row has two conditions: *If value [ ] [ ] [Number] and [ ] [ ]
     [Number] then [colour]*.
   - Rule 1: **is greater than** `0` **Number**, and **is less than or equal
     to** **Maximum**, then green.
   - **+ New rule**. Rule 2: **is greater than or equal to** **Minimum**, and
     **is less than** `0` **Number**, then red.
   - Click **OK**. A value of exactly 0 matches neither rule and keeps the
     normal colour.

   Keep **Number** beside each `0`: **Percent** means a percentage of the
   range between the lowest and highest values, not the value itself.
4. **As-of card**: click an empty spot → Visualizations → **Card** icon. Drag
   `last_game_date` into **Fields**; in the well, its arrow → **Latest**.
   **Format visual** → **General** → **Title** → on, text `As of`.

### Season trend (`mart_standings_history`)

1. **Line chart**: Visualizations → **Line chart** icon. Drag `as_of_date` to
   **X-axis**, `win_pct` to **Y-axis**, `team_abbr` to **Legend**.
   - In the **X-axis** well, click the arrow on `as_of_date` and choose
     `as_of_date` itself, not **Date Hierarchy**, so the axis shows days.
   - In the **Y-axis** well, click the arrow on `win_pct` → **Maximum** (see
     the note below).
2. **Slicers**: add a **Slicer** with `conference`, and another with
   `team_abbr` (keep it multi-select, so you can pick a few teams; 30 lines
   are unreadable).
3. **Games behind**: copy the line chart (Ctrl+C, Ctrl+V), drag the copy
   below, and in its **Y-axis** well replace `win_pct` with `games_behind`
   (again **Maximum**).

> **Remember: a snapshot table is semi-additive.** Each row is a team's record
> *as of* a date, so `wins` on 1 Dec already includes November's wins.
> Summing `wins` across dates is meaningless.
> **Why:** with one row per team per date, **Maximum** shows the row's own
> value; **Sum** would add teams or dates together the moment a filter is
> removed. Over time, plot these columns; never total them.

### Team explorer (facts and measures)

1. **Date slicer**: Slicer with `Calendar[Date]`. Format visual → **Slicer
   settings** → **Style: Between** (a date range with a slider).
2. **Conference slicer**: Slicer with `dim_team[conference]`.
3. **Matrix**: Visualizations → **Matrix** icon. **Rows**:
   `dim_team[team_name]`. **Values**: `Games`, `Win %`, `Net Rating`, `Pace`,
   `Points per Game`.
4. **Home vs away**: Visualizations → **Clustered bar chart**. **Y-axis**:
   `fct_team_game[is_home]`. **X-axis**: `Win %`.
5. **Net rating by month**: Visualizations → **Clustered column chart**.
   **X-axis**: `Calendar[Month]`. **Y-axis**: `Net Rating`. If the months are
   out of order: click the **…** (More options) at the top of the chart →
   **Sort axis** → `Month` → then **Sort ascending**.

The "all pages" filters from step 11a already apply here.

### Leaders (`mart_daily_leaders`)

1. **Date slicer**: Slicer with `game_date`. Format visual → **Slicer
   settings** → **Style: Dropdown**; **Selection** → **Single select** on.
2. **Table**: `daily_rank`, `player_name`, `team_abbr`, `opponent_abbr`,
   `pts`, `reb`, `ast`, `game_score`. Set `daily_rank` to **Don't
   summarize** in the well if it shows a total; click its header to sort.

### Players (`mart_player_consistency`)

1. **Scatter chart**: Visualizations → **Scatter chart** icon.
   **X-axis**: `avg_pts`. **Y-axis**: `stddev_pts`. **Values** (or
   **Details**): `player_name`. **Size**: `avg_minutes`.
   Each well's arrow → **Don't summarize** (or **Average**), so each dot is
   one player.
2. **Tooltips** well: `pts_cv`, `season_ts_pct`, `games_played`. Hovering a
   dot shows them.

### Titles

For each visual: select it → **Format visual** → **General** → **Title** →
type what the numbers are, for example "Net rating per 100 possessions,
regular season, average of games".

> **Remember: one question per page, and say what the numbers are.**
> **Why:** a precise title stops a reader comparing two numbers that measure
> different things.

## 13. Refresh

1. Wait until the morning run has finished: about 09:05 UTC (11:05 in
   Johannesburg).
2. On the **Home** tab, click **Refresh**.
3. The first refresh of the day waits while the warehouse starts. When it
   finishes, the Standings **As of** card shows the newest date.
4. **File → Save**.

> **Remember: an Import report is a snapshot.** It does not change until
> someone refreshes it. The Standings "As of" card shows which day you are
> looking at.
> **Why:** if Power BI and Databricks disagree, check the refresh time before
> you look for a bug.

> **Remember: a refresh is a full reload here.** Each refresh queries every
> table again; at this size that takes seconds.
> **Why:** incremental refresh exists for tables with millions of rows; it is
> not worth its complexity for this data.

## 14. Save it and show it

1. Keep `nba.pbix` **outside this repository** (step 4 saved it there). The
   file holds the imported data and the server hostname and HTTP path from
   step 2. As a safety net, add a line `*.pbix` to the repo's `.gitignore`.
2. **Screenshots**: open each page, press **Windows + Shift + S**, drag a box
   around the canvas, click the notification that appears, and save the image
   as `docs/img/powerbi-<page>.png` in the repo.
3. **Write-up**: a short section in the README with the model (the table in
   step 9), the measures (step 10) and the reconciliation (step 11).
4. Optional: a 30-second screen recording of the slicers working
   (**Windows + Alt + R** starts and stops Xbox Game Bar recording).

> **Remember: the write-up is the part reviewers read.** A screenshot shows
> you can make a chart; "facts in a star schema, measures reconciled to the
> tested marts, Import because gold changes daily" shows you know why.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| `databricks` finds nothing in Get Data | The connector was never downloaded | Step 5, "If `databricks` finds nothing". |
| Sign-in fails, or a refresh says the credentials are invalid | The token expired (90 days) or was revoked | Create a new token (step 3). Then **File → Options and settings → Data source settings** → click the Databricks source → **Edit Permissions** → under **Credentials**, **Edit** → paste it → **Save**. |
| The first refresh takes a minute or times out | The warehouse was stopped and is starting | Wait and click **Refresh** again. |
| `gold` is missing from the Navigator | Wrong catalog, or the token's user has no access to it | Check **Catalog** is `nba`. In Databricks, **Catalog** → `nba` → `gold` → **Permissions** tab. |
| A visual's numbers are far too large | A rank, year or count is being summed | Step 7b for the column, or the field's arrow in the well → **Don't summarize**. |
| "Column … contains a duplicate value … not allowed for a many to one relationship" | The fact is in the second (one-side) slot of the relationship | Step 9b: fact first, dimension second, **Many to one**; or swap to **One to many**. |
| "There are ambiguous paths between…" | A relationship set to **Both**, or one autodetect created | Model view: double-click the line → **Cross filter direction: Single**, or right-click the line → **Delete**. |
| A date slicer does nothing to a visual | The visual is built on a mart | Expected: marts have no date (step 9). Build it from the facts. |
| Explorer totals do not match Standings | The season or regular-season filter is missing | Step 11a. |
| The opponent relationship is dashed | It is meant to be inactive | Use it through `USERELATIONSHIP` (step 10). |
| Months sort Apr, Dec, Feb… | `Month` is not sorted by `Month Number` | Step 8c. |
| A visual appeared on top of another instead of a new one | A visual was selected when you clicked a visual icon | Ctrl+Z, click an empty spot on the canvas, then the icon. |

## Checklist of concepts

1. Desktop builds, the Service shares and needs a licence.
2. Power BI queries the SQL warehouse; every refresh starts it.
3. One token per tool; Power BI keeps it outside the `.pbix`.
4. Turn off autodetected relationships and design them yourself.
5. Import copies a snapshot; DirectQuery asks the warehouse on every click.
6. Use only `nba.gold`; keep transformations in dbt, not Power Query.
7. Types come from upstream; Power BI sums numbers by default, so set ranks and years to Don't summarize.
8. One marked date table, related to every fact.
9. Star schema: dimensions filter facts, one way, many-to-one.
10. A role-playing dimension needs an inactive relationship and `USERELATIONSHIP`.
11. Marts are pre-aggregated: they answer fixed questions and cannot be sliced by date.
12. Measures follow the filter context; calculated columns do not.
13. `DIVIDE` instead of `/`; `CALCULATE` changes the filter context.
14. An average of ratios is not a ratio of sums; say which one you show.
15. Filter the facts to the current regular season to match the marts.
16. Reconcile BI numbers to the tested marts before trusting a visual.
17. Snapshot columns are semi-additive: plot them over time, never sum them.
18. An Import report is only as fresh as its last refresh; show the as-of date.
19. Keep the `.pbix` out of the public repo; commit screenshots and the write-up.
