CREATE OR REPLACE FUNCTION public.get_sale_order_summary(
    p_start_date DATE DEFAULT NULL,
    p_end_date DATE DEFAULT NULL,
    p_product_type VARCHAR DEFAULT NULL,
    p_gender CHAR(1) DEFAULT NULL,
    p_status VARCHAR DEFAULT NULL,
    p_age_group VARCHAR DEFAULT NULL,
    p_sort_by VARCHAR DEFAULT 'date_desc'
)
RETURNS TABLE (
    order_id INTEGER,
    order_datetime TIMESTAMP WITHOUT TIME ZONE,
    customer_name VARCHAR(50),
    gender CHAR(1),
    age INTEGER,
    product_name VARCHAR(255),
    category VARCHAR(50),
    quantity NUMERIC,
    unit_price NUMERIC,
    total_amount NUMERIC,
    status VARCHAR(10),
    -- Summary KPI aggregations across the filtered result set
    summary_total_orders BIGINT,
    summary_total_revenue NUMERIC,
    summary_total_customers BIGINT,
    summary_avg_order_value NUMERIC
)
LANGUAGE plpgsql
AS $$
BEGIN
    RETURN QUERY
    WITH filtered_data AS (
        SELECT
            so.id AS order_id,
            so.order_datetime,
            m.username AS customer_name,
            m.gender,
            EXTRACT(YEAR FROM AGE(CURRENT_DATE, m.dob))::INTEGER AS age,
            p.name AS product_name,
            p.product_type AS category,
            soi.quantity,
            p.unit_price,
            (soi.quantity * p.unit_price) AS total_amount,
            so.status
        FROM public.sale_order so
        JOIN public.member m ON so.member_id = m.id
        JOIN public.sale_order_item soi ON so.id = soi.sale_order_id
        JOIN public.product p ON soi.product_id = p.id
        WHERE (p_start_date IS NULL OR so.order_datetime::DATE >= p_start_date)
          AND (p_end_date IS NULL OR so.order_datetime::DATE <= p_end_date)
          AND (p_product_type IS NULL OR p_product_type = '' OR p.product_type = p_product_type)
          AND (p_gender IS NULL OR p_gender = '' OR m.gender = p_gender)
          AND (p_status IS NULL OR p_status = '' OR so.status = p_status)
          AND (
              p_age_group IS NULL OR p_age_group = '' OR
              (p_age_group = '18-25' AND EXTRACT(YEAR FROM AGE(CURRENT_DATE, m.dob)) BETWEEN 18 AND 25) OR
              (p_age_group = '26-35' AND EXTRACT(YEAR FROM AGE(CURRENT_DATE, m.dob)) BETWEEN 26 AND 35) OR
              (p_age_group = '36-50' AND EXTRACT(YEAR FROM AGE(CURRENT_DATE, m.dob)) BETWEEN 36 AND 50) OR
              (p_age_group = '51+'   AND EXTRACT(YEAR FROM AGE(CURRENT_DATE, m.dob)) >= 51)
          )
    ),
    kpi_stats AS (
        SELECT
            COUNT(DISTINCT fd.order_id) AS total_orders,
            COALESCE(SUM(fd.total_amount), 0) AS total_revenue,
            COUNT(DISTINCT fd.customer_name) AS total_customers,
            CASE 
                WHEN COUNT(DISTINCT fd.order_id) > 0 
                THEN ROUND(SUM(fd.total_amount) / COUNT(DISTINCT fd.order_id), 2)
                ELSE 0 
            END AS avg_order_value
        FROM filtered_data fd
    )
    SELECT
        fd.order_id,
        fd.order_datetime,
        fd.customer_name,
        fd.gender,
        fd.age,
        fd.product_name,
        fd.category,
        fd.quantity,
        fd.unit_price,
        fd.total_amount,
        fd.status,
        kpi.total_orders,
        kpi.total_revenue,
        kpi.total_customers,
        kpi.avg_order_value
    FROM filtered_data fd
    CROSS JOIN kpi_stats kpi
    ORDER BY
        CASE WHEN p_sort_by = 'date_desc'   THEN fd.order_datetime END DESC,
        CASE WHEN p_sort_by = 'date_asc'    THEN fd.order_datetime END ASC,
        CASE WHEN p_sort_by = 'amount_desc' THEN fd.total_amount END DESC,
        CASE WHEN p_sort_by = 'amount_asc'  THEN fd.total_amount END ASC,
        CASE WHEN p_sort_by = 'qty_desc'    THEN fd.quantity END DESC,
        fd.order_id DESC;
END;
$$;

-- Grouped sales analytics. All grouping, aggregation, and sorting stays here
CREATE OR REPLACE FUNCTION public.get_sales_analytics(
    p_start_date DATE DEFAULT NULL,
    p_end_date DATE DEFAULT NULL,
    p_product_type VARCHAR DEFAULT NULL,
    p_gender CHAR(1) DEFAULT NULL,
    p_status VARCHAR DEFAULT NULL,
    p_age_group VARCHAR DEFAULT NULL,
    p_group_by VARCHAR DEFAULT 'product',
    p_sort_by VARCHAR DEFAULT 'revenue_desc'
)
RETURNS TABLE (
    group_label VARCHAR,
    order_count BIGINT,
    total_quantity NUMERIC,
    total_spending NUMERIC,
    average_order_value NUMERIC
)
LANGUAGE sql
AS $$
    WITH filtered_data AS (
        SELECT
            so.id AS order_id,
            m.username AS customer_name,
            EXTRACT(YEAR FROM AGE(CURRENT_DATE, m.dob))::INTEGER AS age,
            p.name AS product_name,
            soi.quantity,
            (soi.quantity * p.unit_price) AS total_amount
        FROM public.sale_order so
        JOIN public.member m ON so.member_id = m.id
        JOIN public.sale_order_item soi ON so.id = soi.sale_order_id
        JOIN public.product p ON soi.product_id = p.id
        WHERE (p_start_date IS NULL OR so.order_datetime::DATE >= p_start_date)
          AND (p_end_date IS NULL OR so.order_datetime::DATE <= p_end_date)
          AND (p_product_type IS NULL OR p_product_type = '' OR p.product_type = p_product_type)
          AND (p_gender IS NULL OR p_gender = '' OR m.gender = p_gender)
          AND (p_status IS NULL OR p_status = '' OR so.status = p_status)
          AND (
              p_age_group IS NULL OR p_age_group = '' OR
              (p_age_group = '18-25' AND EXTRACT(YEAR FROM AGE(CURRENT_DATE, m.dob)) BETWEEN 18 AND 25) OR
              (p_age_group = '26-35' AND EXTRACT(YEAR FROM AGE(CURRENT_DATE, m.dob)) BETWEEN 26 AND 35) OR
              (p_age_group = '36-50' AND EXTRACT(YEAR FROM AGE(CURRENT_DATE, m.dob)) BETWEEN 36 AND 50) OR
              (p_age_group = '51+' AND EXTRACT(YEAR FROM AGE(CURRENT_DATE, m.dob)) >= 51)
          )
    ), grouped_data AS (
        SELECT
            CASE
                WHEN p_group_by = 'member' THEN fd.customer_name
                WHEN p_group_by = 'age_group' THEN
                    CASE
                        WHEN fd.age BETWEEN 18 AND 25 THEN '18-25'
                        WHEN fd.age BETWEEN 26 AND 35 THEN '26-35'
                        WHEN fd.age BETWEEN 36 AND 50 THEN '36-50'
                        WHEN fd.age >= 51 THEN '51+'
                        ELSE 'Other'
                    END
                ELSE fd.product_name
            END::VARCHAR AS group_label,
            COUNT(DISTINCT fd.order_id) AS order_count,
            COALESCE(SUM(fd.quantity), 0) AS total_quantity,
            COALESCE(SUM(fd.total_amount), 0) AS total_spending,
            CASE WHEN COUNT(DISTINCT fd.order_id) > 0
                 THEN ROUND(SUM(fd.total_amount) / COUNT(DISTINCT fd.order_id), 2)
                 ELSE 0 END AS average_order_value
        FROM filtered_data fd
        GROUP BY 1
    )
    SELECT gd.group_label, gd.order_count, gd.total_quantity,
           gd.total_spending, gd.average_order_value
    FROM grouped_data gd
    ORDER BY
        CASE WHEN p_sort_by = 'orders_desc' THEN gd.order_count END DESC,
        CASE WHEN p_sort_by = 'quantity_desc' THEN gd.total_quantity END DESC,
        CASE WHEN p_sort_by = 'revenue_desc' THEN gd.total_spending END DESC,
        CASE WHEN p_sort_by = 'average_desc' THEN gd.average_order_value END DESC,
        gd.group_label ASC;
$$;
