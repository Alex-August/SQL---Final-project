#1
WITH MonthlyStats AS (
    SELECT 
        ID_client,
        DATE_FORMAT(date_new, '%Y-%m') AS month_year,
        SUM(Sum_payment) AS monthly_sum,
        COUNT(Id_check) AS count_ops_month,
        AVG(Sum_payment) AS avg_check_month
    FROM transactions
    WHERE date_new BETWEEN '2015-06-01' AND '2016-06-01'
    GROUP BY ID_client, month_year
),

LoyalClients AS (
    SELECT 
        ID_client
    FROM MonthlyStats
    GROUP BY ID_client
    HAVING COUNT(DISTINCT month_year) >= 12
)

SELECT 
    m.ID_client,
    m.month_year,
    m.monthly_sum AS sum_per_month,
    m.count_ops_month,
    m.avg_check_month AS avg_check_in_month,
    
    SUM(m.monthly_sum) OVER(PARTITION BY m.ID_client) / 12 AS avg_monthly_total,
    SUM(m.count_ops_month) OVER(PARTITION BY m.ID_client) AS total_ops_year
FROM MonthlyStats m
JOIN LoyalClients l ON m.ID_client = l.ID_client
ORDER BY m.ID_client, m.month_year;

#2

WITH MonthlyBase AS (
    SELECT 
        DATE_FORMAT(t.date_new, '%Y-%m') AS month_year,
        t.ID_client,
        t.Id_check,
        t.Sum_payment,
        CASE 
            WHEN c.Gender IS NULL OR c.Gender = '' THEN 'NA' 
            ELSE c.Gender 
        END AS Gender
    FROM transactions t
    LEFT JOIN customers c ON t.ID_client = c.Id_client
    WHERE t.date_new >= '2015-06-01' AND t.date_new < '2016-06-01'
),
MonthlyAgg AS (
    SELECT 
        month_year,
        SUM(Sum_payment) AS m_total_sum,
        COUNT(Id_check) AS m_total_ops,
        COUNT(DISTINCT ID_client) AS m_unique_clients,
        AVG(Sum_payment) AS m_avg_check
    FROM MonthlyBase
    GROUP BY month_year
),
YearlyTotal AS (
    SELECT 
        SUM(m_total_sum) AS year_total_sum,
        SUM(m_total_ops) AS year_total_ops
    FROM MonthlyAgg
)
SELECT 
    a.month_year,
    ROUND(a.m_avg_check, 2) AS avg_check_in_month,
    ROUND(a.m_total_ops / a.m_unique_clients, 2) AS avg_ops_per_client,
    a.m_unique_clients AS active_clients,
    
    ROUND((a.m_total_ops / (SELECT year_total_ops FROM YearlyTotal)) * 100, 2) AS share_of_year_ops_pct,
    ROUND((a.m_total_sum / (SELECT year_total_sum FROM YearlyTotal)) * 100, 2) AS share_of_year_sum_pct,
    
    ROUND(COUNT(CASE WHEN b.Gender = 'M' THEN 1 END) / COUNT(*) * 100, 2) AS M_ops_pct,
    ROUND(COUNT(CASE WHEN b.Gender = 'F' THEN 1 END) / COUNT(*) * 100, 2) AS F_ops_pct,
    ROUND(COUNT(CASE WHEN b.Gender = 'NA' THEN 1 END) / COUNT(*) * 100, 2) AS NA_ops_pct,
    
    ROUND(SUM(CASE WHEN b.Gender = 'M' THEN b.Sum_payment ELSE 0 END) / a.m_total_sum * 100, 2) AS M_spending_pct,
    ROUND(SUM(CASE WHEN b.Gender = 'F' THEN b.Sum_payment ELSE 0 END) / a.m_total_sum * 100, 2) AS F_spending_pct,
    ROUND(SUM(CASE WHEN b.Gender = 'NA' THEN b.Sum_payment ELSE 0 END) / a.m_total_sum * 100, 2) AS NA_spending_pct

FROM MonthlyAgg a
JOIN MonthlyBase b ON a.month_year = b.month_year
GROUP BY a.month_year;

#3
WITH BaseData AS (
    SELECT 
        t.Id_check,
        t.Sum_payment,
        t.date_new,
        QUARTER(t.date_new) AS qrt,
        YEAR(t.date_new) AS yr,
        CASE 
            WHEN c.Age IS NULL OR c.Age = 0 THEN 'Нет данных'
            ELSE CONCAT(FLOOR(c.Age / 10) * 10, '-', (FLOOR(c.Age / 10) * 10) + 9)
        END AS age_group
    FROM transactions t
    LEFT JOIN customers c ON t.ID_client = c.Id_client
    WHERE t.date_new BETWEEN '2015-06-01' AND '2016-06-01'
),
OverallStats AS (
    SELECT 
        age_group,
        SUM(Sum_payment) AS total_sum_all,
        COUNT(Id_check) AS total_ops_all
    FROM BaseData
    GROUP BY age_group
)
SELECT 
    b.age_group,
    CONCAT(b.yr, '-Q', b.qrt) AS quarter_period,
    o.total_sum_all,
    o.total_ops_all,
    
    ROUND(AVG(b.Sum_payment), 2) AS avg_check_qrt,
    COUNT(b.Id_check) AS ops_count_qrt,
    
    ROUND(COUNT(b.Id_check) / SUM(COUNT(b.Id_check)) OVER(PARTITION BY b.yr, b.qrt) * 100, 2) AS ops_share_qrt_pct,
    ROUND(SUM(b.Sum_payment) / SUM(SUM(b.Sum_payment)) OVER(PARTITION BY b.yr, b.qrt) * 100, 2) AS sum_share_qrt_pct
FROM BaseData b
JOIN OverallStats o ON b.age_group = o.age_group
GROUP BY b.age_group, b.yr, b.qrt
ORDER BY b.age_group, b.yr, b.qrt;