---
name: pr-body
description: Write a pull request body a reviewer can act on - why first, what changed, how it was validated, what happens after merge, and the risks. Use when opening or rewriting a PR in this repo. Triggers: "write PR description", "PR body", "open a PR", "gh pr create".
---

# PR body

A PR body answers one question for a reviewer who wasn't there: is this change right, and what happens once it merges? Read the diff first, then write.

## Language

- **Why before what.** Open with the problem and who has it.
- **Short sentences, plain words.** No "This PR aims to...".
- **Numbers with evidence.** "Net demand for the week of Nov 23 moves from $5.23M to $5.19M (query id `01b8...`)" beats "small change".
- **Say what you didn't check.** "I didn't run the prod DAG." Never tick a box you didn't do.
- **Describe the final state**, not your work diary.

## Structure

Use the repo template (`.github/pull_request_template.md`):

1. **Why.** One short paragraph.
2. **What changed.** Group by kind: semantic views, agents, models, DAGs. Say new or edited.
3. **How I validated it.** The `dbt build --select ... --target dev` you ran, the result, and the dev-vs-prod comparison for any changed metric.
4. **After merge.** Which DAG and task builds it, and anything to trigger once, in order. "Nothing" is a valid answer; write it.
5. **Risks.** What could break, for whom, and how to roll back (revert the PR; the next DAG run redeploys the old definition).

## The two after-merge surprises

- **A reader runs before what it reads exists.** A semantic view on a new table fails until the model that builds the table has run once. Say which task to run first.
- **An agent change ships with its view.** If the PR changes both, the view must deploy first. The agents DAG runs after the semantic views DAG; if you need it sooner, say to trigger `dbt_semantic_views` and then `dbt_cortex_agents`.

## Before you open it

- Does the first paragraph say why, without the diff?
- Is every number backed by a query id or a link?
- Is there a line for what you didn't verify?
- Is "After merge" there?
- Did the owner in CODEOWNERS get pulled in as a reviewer?
