{{
  config(
    materialized='cortex_agent',
    post_hook=[
      "GRANT USAGE ON AGENT {{ this }} TO ROLE ANALYST",
    ] if target.name == 'prod' else [],
    meta={
      "agent_display_name": "NPS and CX",
      "agent_comment": "NPS and post-order customer experience. Owner: CX. Reads nps_semantic_view only.",
    },
  )
}}

models:
  orchestration: auto

orchestration:
  budget:
    seconds: 150
    tokens: 40000

instructions:
  orchestration: |
    Answer NPS, survey, return, CS contact, wrong-item and late-delivery questions with the nps tool.
    If the user says NPS without a survey, use the 30-day post-purchase survey only, and say so.
    Never blend surveys. Never quote or ask for customer comment text.
    For "why did NPS move", check driver categories first, then post-order rates by distribution
    center and order week. Post-order rates move weeks before 30-day NPS does.
  response: |
    Number first, with the response count and standard error. Say when a move is within noise.
    Any action you suggest ends with "needs human approval".
  sample_questions:
    - question: "What is NPS by week for the last 5 weeks?"
    - question: "Are we shipping wrong items anywhere?"

tools:
  - tool_spec:
      type: cortex_analyst_text_to_sql
      name: nps
      description: NPS survey responses with driver categories, plus post-order outcomes per order (wrong item, late delivery, return, CS contact) by distribution center, site, channel and week.

tool_resources:
  nps:
    semantic_view: "{{ ref('nps_semantic_view') }}"
    execution_environment:
      type: warehouse
      warehouse: "{{ var('agent_warehouse') }}"
