{{
    config(
        materialized="semantic_view_create_or_alter",
        meta={
            "custom_instructions": "If the user says NPS without naming a survey, use the 30-day post-purchase survey only (nps.is_primary_survey) and say so. Never combine surveys into one NPS. Exclude TEST orders. Report NPS with its response count and standard error. Use response date for NPS trends; use the NPS order date only when the user asks about orders placed in a period. Comment text is never available. For operational problems (wrong items, a distribution center, contacts up), look at post_order rates by distribution center and order week first: they move weeks before 30-day NPS does.",
            "verified_queries": [
                {
                    "name": "nps_by_week",
                    "question": "What is NPS by week for the last 5 weeks?",
                    "sql": "SELECT DATE_TRUNC('week', response_date) AS response_week, COUNT(*) AS responses, 100 * (SUM(IFF(score >= 9, 1, 0)) - SUM(IFF(score <= 6, 1, 0))) / NULLIF(COUNT(*), 0) AS nps FROM __nps WHERE is_primary_survey AND response_date >= DATEADD(week, -5, CURRENT_DATE) GROUP BY 1 ORDER BY 1",
                    "use_as_onboarding_question": true
                }
            ]
        }
    )
}}

tables (
    nps as {{ source('commerce', 'fact_nps_response') }} primary key (order_ref_num, source)
        with synonyms=('survey responses', 'NPS responses')
        comment='One row per order and survey response. Comment text is not exposed.',
    post_order as {{ source('commerce', 'fact_post_order') }} primary key (order_ref_num)
        with synonyms=('post-order', 'order outcomes')
        comment='One row per order: wrong item, late delivery, return, CS contact, appeasement.',
    sites as {{ source('commerce', 'dim_site') }} primary key (site_id)
        comment='One row per selling site.'
)
relationships (
    nps_to_post_order as nps(order_ref_num) references post_order(order_ref_num),
    post_order_to_sites as post_order(selling_site_id) references sites(site_id)
)
facts (
    nps.is_promoter as iff(nps_score >= 9, 1, 0),
    nps.is_detractor as iff(nps_score <= 6, 1, 0),
    nps.score as nps_score,
    post_order.wrong_item_flag as iff(is_wrong_item, 1, 0),
    post_order.late_flag as iff(is_late_delivery, 1, 0),
    post_order.return_flag as iff(has_return, 1, 0),
    post_order.contact_flag as iff(has_cs_contact, 1, 0)
)
dimensions (
    nps.survey_label as survey_label
        with synonyms=('survey')
        comment='The 30-day post-purchase survey is "the" NPS. Never blend surveys.',
    nps.is_primary_survey as is_primary_survey
        comment='TRUE only for the 30-day post-purchase survey. Default when the user says NPS.',
    nps.response_date as response_date
        comment='Date the customer answered. Default date for NPS trends.',
    nps.response_week as date_trunc('week', response_date),
    nps.nps_order_date as order_date
        comment='Date of the order the response is about. Use for order-cohort questions.',
    nps.driver_category as driver_category
        with synonyms=('driver', 'reason')
        comment='The driver the respondent picked (closed list).',
    nps.nps_channel as channel,
    nps.nps_device as device_type,
    post_order.po_order_date as order_date,
    post_order.po_order_week as date_trunc('week', order_date),
    post_order.po_dc as dc_cd
        with synonyms=('distribution center', 'DC', 'warehouse'),
    post_order.return_reason as return_reason,
    post_order.contact_reason as contact_reason,
    post_order.order_type as order_type
        comment='STANDARD or TEST. Exclude TEST by default.',
    sites.site_name as site_name
        with synonyms=('site', 'store')
)
metrics (
    nps.responses as count(nps.order_ref_num)
        comment='Survey responses.',
    nps.nps_value as 100 * (sum(nps.is_promoter) - sum(nps.is_detractor)) / nullif(count(nps.order_ref_num), 0)
        with synonyms=('NPS', 'net promoter score')
        comment='% promoters (9-10) minus % detractors (0-6), from -100 to +100.',
    nps.nps_standard_error as 100 * sqrt(
        (sum(nps.is_promoter) / nullif(count(nps.order_ref_num), 0)
         + sum(nps.is_detractor) / nullif(count(nps.order_ref_num), 0)
         - power(sum(nps.is_promoter) / nullif(count(nps.order_ref_num), 0) - sum(nps.is_detractor) / nullif(count(nps.order_ref_num), 0), 2))
        / nullif(count(nps.order_ref_num), 0))
        comment='Standard error of NPS. 95% interval = NPS +/- 1.96 x SE.',
    nps.detractor_rate as sum(nps.is_detractor) / nullif(count(nps.order_ref_num), 0),
    post_order.order_count as count(post_order.order_ref_num),
    post_order.wrong_item_rate as avg(post_order.wrong_item_flag)
        with synonyms=('mis-ship rate'),
    post_order.late_delivery_rate as avg(post_order.late_flag),
    post_order.return_rate as avg(post_order.return_flag)
        comment='Orders younger than about 30 days are not final.',
    post_order.contact_rate as avg(post_order.contact_flag)
        with synonyms=('CS contact rate')
)
