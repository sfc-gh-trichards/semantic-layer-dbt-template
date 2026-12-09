---
name: semantic-view-authoring
description: Write or change a semantic view in this repo. Covers the DDL rules that trip people up, how to pick tables, how to add verified queries and instructions, and how to test. Use when adding a metric, dimension, table or verified query to a semantic view, or creating a new one. Triggers: "semantic view", "add a metric", "add a dimension", "new semantic view", "verified query", "Cortex Analyst".
---

# Semantic view authoring

Every metric is defined once, in its domain's semantic view. Claude, Snowflake Intelligence, BI tools and Streamlit apps all read it from there. So a change here changes every answer. Be careful, and test it.

## Where things go

```
dbt/models/semantic_views/<name>.sql   the DDL body (tables, relationships, facts, dimensions, metrics)
dbt/models/semantic_views/<name>.yml   description + test_semantic_view tests
dags/dbt_semantic_views_dag.py         one line: "<name>": ["owner@company.com"]
.github/CODEOWNERS                     one line: the owning team
```

The model uses `materialized="semantic_view_create_or_alter"`. Put Cortex Analyst extras in `config(meta=...)`: `custom_instructions` (a string) and `verified_queries` (a list).

## The rule that breaks the most builds

```
table_alias.NAME_PEOPLE_QUERY  AS  EXPRESSION_ON_THE_BASE_TABLE
```

The left side is the name. The right side is real SQL against the base table's columns.

```sql
-- WRONG: looks for a column called business_unit
employee.esi_business_unit_name as business_unit
-- RIGHT: the name is business_unit, the column is esi_business_unit_name
employee.business_unit as esi_business_unit_name
```

## Other rules

1. **A metric or fact can't share a name with a physical column** it's built on. `order_items.net_demand as sum(net_demand)` fails with a cycle. Use `net_demand_amount` for the fact and `total_net_demand` for the metric.
2. **Categorical labels are dimensions, not facts.** Facts are measures; you can't group by them.
3. **One path between two tables.** If table A reaches table C both directly and through B, filters on C break. Keep one relationship.
4. **No casts in relationship columns.** `table(col::date)` is a syntax error. Make a dimension with the cast and use that.
5. **Check real values before writing a CASE or filter.** Run `select distinct col` first. A casing mismatch silently sends every row to the ELSE branch.
6. **No billion-row tables.** Build a daily aggregate in dbt (`<thing>_day_fact`) and point the view at that.
7. **Verified query SQL uses the view's logical names**: `FROM __<table_alias>`, columns by their fact and dimension names, not physical column names.
8. **Put a comment on anything with a trap**: default filters, which survey is "the" NPS, which date to trend on. Agents read the comments.

## What semantic views can't do

| Pattern | Do this instead |
|---|---|
| Sliding-window distinct counts (WAU/MAU) as one metric | Query daily distinct entities from the view, then count over the window outside it |
| LATERAL FLATTEN | Flatten in an upstream dbt model |
| UNION ALL across tables | Union upstream |
| UDFs | Native SQL, or precompute upstream |
| FULL OUTER JOIN | Precompute upstream |

## Test it

Every view gets at least one `test_semantic_view` per metric family in its `.yml`. The test runs a `SEMANTIC_VIEW()` query and fails if it returns no rows. That catches broken definitions and stale data, and the failure emails the owner.

```bash
cd dbt
dbt build --select <name> --target dev
```

Then ask the agent that reads this view one real question and check the number against a query you trust.
