# Issue tracking and triage

Issues are tracked in [GitHub Issues](https://github.com/mfanafuthimhlanga/nba-season-pipeline/issues).
`docs/issues.md` is the archive of issues 1–44, from before the move. It is
no longer updated.

## Opening an issue

Choose a template:

| Template | Use it for | Labels it adds |
|---|---|---|
| Job or test failure | a red `nba_daily` or `nba_backfill` run, a failed dbt test, red CI | `bug`, `needs-triage` |
| Data quality | data that is wrong, missing or surprising, with or without a failing test | `data-quality`, `needs-triage` |
| Change or decision | a new model, an improvement, or a choice between options | `needs-triage` |

The repo is public: never paste the workspace host, an HTTP path, a token or an
e-mail address. A job name and run id are enough to find a run.

## Triage

Every issue labelled `needs-triage` gets, within a day:

1. **One priority**

   | Label | Meaning | Fix by |
   |---|---|---|
   | `P1` | the daily job is red, or gold is stale | today |
   | `P2` | wrong or risky, but the daily job runs | this week |
   | `P3` | an improvement or a clean-up | when there is time |

2. **One or more areas:** `area: ingest`, `area: dbt`, `area: job`, `area: docs`.
3. **A type, if the template did not set one:** `bug`, `data-quality`, `enhancement`, `documentation`.
4. **`decision`** if it needs a choice before any code, and **`blocked`** if it waits on something outside this repo (ESPN, Databricks).
5. Remove `needs-triage`.

Close at once, with a comment saying why: `duplicate`, `invalid`, or `wontfix`
(the old register's "accepted").

To see what needs triage: `gh issue list --label needs-triage`.

## Closing an issue

- **Fixed in code:** the PR body says `Fixes #<n>`, so merging closes the
  issue. Before merging, add a comment to the issue with how the fix was
  verified (a dbt build, a query, a run).
- **Fixed in the workspace** (a job setting, an alert): close it with a comment
  saying what was changed and when, and re-export the job if its definition
  changed (`deploy/export_job.py`).
- **Data that resolved itself** (ESPN corrected a box score): close it with the
  query that shows the data is now right.

## Numbers

GitHub numbers issues and pull requests from one counter, starting at #1. The
archive's issue numbers (1–44) are a separate series: "issue 43" in
`docs/issues.md` and GitHub's #43 are not the same thing. Older commits and PR
titles that say `(#29)`, `(#31)` or `(#38)` mean the archive's numbers.
