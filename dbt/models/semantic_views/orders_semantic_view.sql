{{
    config(
        materialized="semantic_view_create_or_alter",
        meta={
            "custom_instructions": "Exclude TEST orders unless the user asks for them. Weeks start on Monday. Net demand is in USD.",
            "verified_queries": [
                {
                    "name": "weekly_net_demand",
                    "question": "What was net demand by week for the last 8 weeks?",
                    "sql": "SELECT order_week, SUM(net_demand_amount) AS total_net_demand FROM __order_items WHERE order_type <> 'TEST' AND order_date >= DATEADD(week, -8, CURRENT_DATE) GROUP BY order_week ORDER BY order_week",
                    "use_as_onboarding_question": true
                }
            ]
        }
    )
}}

tables (
    order_items as {{ source('commerce', 'fact_order_item') }} primary key (order_ref_num, line_item_id)
        comment='One row per order line. Grain for demand, orders and margin.',
    sites as {{ source('commerce', 'dim_site') }} primary key (site_id)
        comment='One row per selling site.'
)
relationships (
    order_items_to_sites as order_items(selling_site_id) references sites(site_id)
)
facts (
    order_items.net_demand_amount as net_demand
        comment='Line net demand in USD, after promotions.',
    order_items.margin_amount as contribution_margin_less_fixed_costs
        comment='Line contribution margin less fixed costs, in USD.'
)
dimensions (
    order_items.order_date as order_date,
    order_items.order_week as date_trunc('week', order_date)
        comment='Monday the order week starts on.',
    order_items.channel as channel
        with synonyms=('marketing channel'),
    order_items.device_type as device_type,
    order_items.order_type as order_type
        comment='STANDARD or TEST. Exclude TEST by default.',
    sites.site_name as site_name
        with synonyms=('site', 'store')
)
metrics (
    order_items.total_net_demand as sum(order_items.net_demand_amount)
        comment='Net demand in USD.',
    order_items.order_count as count(distinct order_items.order_ref_num)
        with synonyms=('orders'),
    order_items.aov as div0(sum(order_items.net_demand_amount), count(distinct order_items.order_ref_num))
        with synonyms=('average order value'),
    order_items.margin_rate as div0(sum(order_items.margin_amount), sum(order_items.net_demand_amount))
        comment='Contribution margin as a share of net demand.'
)
