-- these are the same 12 queries used in src/db_loader.py, kept here as
-- a standalone reference so they can be run directly in a sql client
-- without going through python

-- 1. average oee per production line, best line first
SELECT
    production_line,
    ROUND(AVG(availability_rate)::numeric, 4) AS avg_availability,
    ROUND(AVG(performance_rate)::numeric, 4)  AS avg_performance,
    ROUND(AVG(quality_rate)::numeric, 4)      AS avg_quality,
    ROUND(AVG(oee)::numeric, 4)               AS avg_oee,
    SUM(actual_output_units)                  AS total_output,
    SUM(good_units)                           AS total_good_units,
    SUM(rejected_units)                       AS total_rejected,
    ROUND(
        100.0 * SUM(rejected_units)
        / NULLIF(SUM(actual_output_units), 0), 2
    )                                         AS rejection_rate_pct
FROM production_log
GROUP BY production_line
ORDER BY avg_oee DESC;

-- 2. which line had the worst oee each month (rank_worst = 1 is the worst)
SELECT
    year,
    month,
    production_line,
    ROUND(AVG(oee)::numeric, 4) AS avg_oee,
    RANK() OVER (
        PARTITION BY year, month
        ORDER BY AVG(oee) ASC
    ) AS rank_worst
FROM production_log
GROUP BY year, month, production_line
ORDER BY year, month, rank_worst;

-- 3. oee and downtime broken down by shift and line
SELECT
    shift,
    production_line,
    ROUND(AVG(availability_rate)::numeric, 4) AS avg_availability,
    ROUND(AVG(performance_rate)::numeric, 4)  AS avg_performance,
    ROUND(AVG(quality_rate)::numeric, 4)      AS avg_quality,
    ROUND(AVG(oee)::numeric, 4)               AS avg_oee,
    SUM(actual_output_units)                  AS total_output,
    ROUND(AVG(downtime_min)::numeric, 2)      AS avg_downtime_min
FROM production_log
GROUP BY shift, production_line
ORDER BY shift, avg_oee DESC;

-- 4. overall monthly oee trend, all lines combined together
SELECT
    year,
    month,
    TO_CHAR(TO_DATE(month::text, 'MM'), 'Month') AS month_name,
    ROUND(AVG(availability_rate)::numeric, 4)    AS avg_availability,
    ROUND(AVG(performance_rate)::numeric, 4)     AS avg_performance,
    ROUND(AVG(quality_rate)::numeric, 4)         AS avg_quality,
    ROUND(AVG(oee)::numeric, 4)                  AS avg_oee,
    SUM(actual_output_units)                     AS total_output,
    SUM(downtime_min)                            AS total_downtime_min
FROM production_log
GROUP BY year, month
ORDER BY year, month;

-- 5. which downtime reasons eat the most minutes overall
SELECT
    downtime_reason,
    COUNT(*)                                      AS occurrence_count,
    SUM(downtime_min)                             AS total_downtime_min,
    ROUND(AVG(downtime_min)::numeric, 2)          AS avg_downtime_min,
    ROUND(
        100.0 * SUM(downtime_min)
        / SUM(SUM(downtime_min)) OVER (), 2
    )                                             AS pct_of_total
FROM downtime_log
GROUP BY downtime_reason
ORDER BY total_downtime_min DESC;

-- 6. same thing but split out per production line too
SELECT
    production_line,
    downtime_reason,
    COUNT(*)                             AS occurrence_count,
    SUM(downtime_min)                    AS total_downtime_min,
    ROUND(AVG(downtime_min)::numeric, 2) AS avg_downtime_min
FROM downtime_log
GROUP BY production_line, downtime_reason
ORDER BY production_line, total_downtime_min DESC;

-- 7. defect types per line, with what % of that line's defects each type is
SELECT
    production_line,
    defect_type,
    COUNT(*)          AS occurrence_count,
    SUM(defect_count) AS total_defects,
    ROUND(
        100.0 * SUM(defect_count)
        / SUM(SUM(defect_count)) OVER (
            PARTITION BY production_line
        ), 2
    )                 AS pct_of_line_defects
FROM defect_log
GROUP BY production_line, defect_type
ORDER BY production_line, total_defects DESC;

-- 8. how well each machine is being used (run time vs planned time)
SELECT
    machine_id,
    COUNT(DISTINCT production_line)           AS lines_operated,
    ROUND(AVG(availability_rate)::numeric, 4) AS avg_availability,
    ROUND(AVG(oee)::numeric, 4)               AS avg_oee,
    SUM(downtime_min)                         AS total_downtime_min,
    SUM(actual_output_units)                  AS total_output,
    ROUND(
        100.0 * SUM(run_time_min)
        / NULLIF(SUM(planned_time_min), 0), 2
    )                                         AS utilization_pct
FROM production_log
GROUP BY machine_id
ORDER BY avg_oee DESC;

-- 9. oee change from the previous quarter, per line (uses LAG to look back)
SELECT
    year,
    quarter,
    production_line,
    ROUND(AVG(oee)::numeric, 4)              AS avg_oee,
    SUM(good_units)                          AS total_good_units,
    SUM(downtime_min)                        AS total_downtime_min,
    LAG(ROUND(AVG(oee)::numeric, 4)) OVER (
        PARTITION BY production_line
        ORDER BY year, quarter
    )                                        AS prev_quarter_oee,
    ROUND(
        (
            AVG(oee)
            - LAG(AVG(oee)) OVER (
                PARTITION BY production_line
                ORDER BY year, quarter
            )
        )::numeric * 100, 2
    )                                        AS oee_change_pct_points
FROM production_log
GROUP BY year, quarter, production_line
ORDER BY production_line, year, quarter;

-- 10. output and rejection rate per product
SELECT
    product,
    COUNT(*)                                      AS total_records,
    SUM(actual_output_units)                      AS total_output,
    SUM(good_units)                               AS total_good_units,
    SUM(rejected_units)                           AS total_rejected,
    ROUND(AVG(oee)::numeric, 4)                   AS avg_oee,
    ROUND(AVG(quality_rate)::numeric, 4)          AS avg_quality_rate,
    ROUND(
        100.0 * SUM(rejected_units)
        / NULLIF(SUM(actual_output_units), 0), 2
    )                                             AS rejection_rate_pct
FROM production_log
GROUP BY product
ORDER BY avg_oee DESC;

-- 11. compares morning vs night oee to see how big the shift gap is
SELECT
    production_line,
    ROUND(AVG(CASE WHEN shift = 'Morning'
        THEN oee END)::numeric, 4)   AS morning_oee,
    ROUND(AVG(CASE WHEN shift = 'Afternoon'
        THEN oee END)::numeric, 4)   AS afternoon_oee,
    ROUND(AVG(CASE WHEN shift = 'Night'
        THEN oee END)::numeric, 4)   AS night_oee,
    ROUND((
        AVG(CASE WHEN shift = 'Morning' THEN oee END)
        - AVG(CASE WHEN shift = 'Night' THEN oee END)
    )::numeric, 4)                   AS day_night_gap
FROM production_log
GROUP BY production_line
ORDER BY day_night_gap DESC;

-- 12. smooths out month-to-month noise with a rolling 3-month average
SELECT
    year,
    month,
    production_line,
    ROUND(AVG(oee)::numeric, 4) AS monthly_avg_oee,
    ROUND(AVG(AVG(oee)) OVER (
        PARTITION BY production_line
        ORDER BY year, month
        ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
    )::numeric, 4)              AS rolling_3m_oee
FROM production_log
GROUP BY year, month, production_line
ORDER BY production_line, year, month;
