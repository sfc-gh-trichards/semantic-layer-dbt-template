{{
  config(
    materialized='cortex_agent',
    post_hook=[
      "GRANT USAGE ON AGENT {{ this }} TO ROLE ANALYST",
    ] if target.name == 'prod' else [],
    meta={
      "agent_display_name": "Orders",
      "agent_comment": "Orders, net demand, AOV and margin. Owner: Core BI. Reads orders_semantic_view only.",
    },
  )
}}

models:
  orchestration: auto

orchestration:
  budget:
    seconds: 120
    tokens: 30000

instructions:
  orchestration: |
    Answer questions about orders, net demand, AOV and margin with the orders tool.
    Never answer a number from general knowledge.
  response: |
    Lead with the number in one line, then the date range and filters you used.
  sample_questions:
    - question: "What was net demand by week for the last 8 weeks?"

tools:
  - tool_spec:
      type: cortex_analyst_text_to_sql
      name: orders
      description: Orders, net demand, AOV and margin by date, week, site, channel and device.

tool_resources:
  orders:
    semantic_view: "{{ ref('orders_semantic_view') }}"
    execution_environment:
      type: warehouse
      warehouse: "{{ var('agent_warehouse') }}"
