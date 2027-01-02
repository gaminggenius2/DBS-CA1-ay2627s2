--
-- PostgreSQL database dump
--

\restrict tJ3tXpfGAr3hIFsDtSKOhm1hHMkM7UtIFOv7Igp4ahAUzkhKzylBpPiYObAQh8k

-- Dumped from database version 18.6
-- Dumped by pg_dump version 18.6

-- Started on 2027-01-02 23:41:51

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- TOC entry 245 (class 1255 OID 121924)
-- Name: create_comment(integer, integer, text, integer); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.create_comment(IN p_review_id integer, IN p_member_id integer, IN p_comment_text text, IN p_parent_comment_id integer DEFAULT NULL::integer)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_review_author_id INTEGER;
    v_parent_review_id INTEGER;
    v_parent_member_id INTEGER;
BEGIN
    IF p_comment_text IS NULL OR LENGTH(TRIM(p_comment_text)) = 0 THEN
        RAISE EXCEPTION 'Comment text cannot be empty.';
    END IF;

    -- Verify review exists and get review author
    SELECT member_id INTO v_review_author_id
    FROM public.review
    WHERE id = p_review_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Review ID % does not exist.', p_review_id;
    END IF;

    -- Business Rule: Review author cannot post a top-level comment on their own review
    IF p_parent_comment_id IS NULL THEN
        IF v_review_author_id = p_member_id THEN
            RAISE EXCEPTION 'Review authors cannot post top-level comments on their own reviews; you may only reply to existing comments.';
        END IF;
    ELSE
        -- Verify parent comment exists and belongs to the same review
        SELECT review_id, member_id INTO v_parent_review_id, v_parent_member_id
        FROM public.comment
        WHERE id = p_parent_comment_id;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Parent comment ID % does not exist.', p_parent_comment_id;
        END IF;

        IF v_parent_review_id <> p_review_id THEN
            RAISE EXCEPTION 'Parent comment does not belong to Review ID %.', p_review_id;
        END IF;

        IF v_review_author_id = p_member_id AND v_parent_member_id = p_member_id THEN
            RAISE EXCEPTION 'Review authors may only reply to comments made by other members.';
        END IF;
    END IF;

    INSERT INTO public.comment (review_id, member_id, parent_comment_id, comment_text, created_at)
    VALUES (p_review_id, p_member_id, p_parent_comment_id, TRIM(p_comment_text), NOW());
END;
$$;


--
-- TOC entry 244 (class 1255 OID 121812)
-- Name: create_review(integer, integer, integer, text); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.create_review(IN p_member_id integer, IN p_product_id integer, IN p_rating integer, IN p_review_text text)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_has_completed_order BOOLEAN;
BEGIN
    -- Validate inputs
    IF p_member_id IS NULL THEN
        RAISE EXCEPTION 'Member ID is required.';
    END IF;

    IF p_product_id IS NULL THEN
        RAISE EXCEPTION 'Product ID is required.';
    END IF;

    IF p_rating IS NULL OR p_rating < 1 OR p_rating > 5 THEN
        RAISE EXCEPTION 'Rating must be between 1 and 5.';
    END IF;

    IF p_review_text IS NULL OR LENGTH(TRIM(p_review_text)) = 0 THEN
        RAISE EXCEPTION 'Review text cannot be empty.';
    END IF;

    -- Check if product exists
    IF NOT EXISTS (SELECT 1 FROM public.product WHERE id = p_product_id) THEN
        RAISE EXCEPTION 'Product ID % does not exist.', p_product_id;
    END IF;

    -- Check if member has a completed order containing this product
    SELECT EXISTS (
        SELECT 1
        FROM public.sale_order so
        JOIN public.sale_order_item soi ON so.id = soi.sale_order_id
        WHERE so.member_id = p_member_id
          AND soi.product_id = p_product_id
          AND so.status = 'COMPLETED'
    ) INTO v_has_completed_order;

    IF NOT v_has_completed_order THEN
        RAISE EXCEPTION 'You can only review products from your completed orders.';
    END IF;

    -- Check for duplicate review
    IF EXISTS (SELECT 1 FROM public.review WHERE member_id = p_member_id AND product_id = p_product_id) THEN
        RAISE EXCEPTION 'You have already reviewed this product. Please update your existing review instead.';
    END IF;

    INSERT INTO public.review (member_id, product_id, rating, review_text, last_updated)
    VALUES (p_member_id, p_product_id, p_rating, TRIM(p_review_text), NOW());
END;
$$;


--
-- TOC entry 246 (class 1255 OID 121926)
-- Name: delete_comment(integer, integer); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.delete_comment(IN p_comment_id integer, IN p_member_id integer)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_owner_id INTEGER;
BEGIN
    SELECT member_id INTO v_owner_id FROM public.comment WHERE id = p_comment_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Comment ID % does not exist.', p_comment_id;
    END IF;

    IF v_owner_id <> p_member_id THEN
        RAISE EXCEPTION 'Unauthorized: You can only delete your own comments.';
    END IF;

    DELETE FROM public.comment WHERE id = p_comment_id;
END;
$$;


--
-- TOC entry 249 (class 1255 OID 121814)
-- Name: delete_review(integer, integer); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.delete_review(IN p_review_id integer, IN p_member_id integer)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_owner_id INTEGER;
BEGIN
    SELECT member_id INTO v_owner_id FROM public.review WHERE id = p_review_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Review ID % does not exist.', p_review_id;
    END IF;

    IF v_owner_id <> p_member_id THEN
        RAISE EXCEPTION 'Unauthorized: You can only delete your own reviews.';
    END IF;

    DELETE FROM public.review WHERE id = p_review_id;
END;
$$;


--
-- TOC entry 251 (class 1255 OID 121925)
-- Name: get_comments(integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_comments(p_review_id integer) RETURNS TABLE(comment_id integer, review_id integer, member_id integer, username character varying, parent_comment_id integer, comment_text text, created_at timestamp without time zone, depth integer, sort_path integer[])
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    WITH RECURSIVE comment_tree AS (
        SELECT 
            c.id AS comment_id,
            c.review_id,
            c.member_id,
            m.username,
            c.parent_comment_id,
            c.comment_text,
            c.created_at,
            0 AS depth,
            ARRAY[c.id] AS sort_path
        FROM public.comment c
        JOIN public.member m ON c.member_id = m.id
        WHERE c.review_id = p_review_id
          AND c.parent_comment_id IS NULL

        UNION ALL

        SELECT 
            c.id AS comment_id,
            c.review_id,
            c.member_id,
            m.username,
            c.parent_comment_id,
            c.comment_text,
            c.created_at,
            ct.depth + 1 AS depth,
            ct.sort_path || c.id AS sort_path
        FROM public.comment c
        JOIN public.member m ON c.member_id = m.id
        JOIN comment_tree ct ON c.parent_comment_id = ct.comment_id
    )
    SELECT * FROM comment_tree
    ORDER BY sort_path ASC;
END;
$$;


--
-- TOC entry 250 (class 1255 OID 121815)
-- Name: get_reviews(integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_reviews(p_member_id integer) RETURNS TABLE(review_id integer, product_id integer, product_name character varying, rating integer, review_text text, last_updated timestamp without time zone)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    SELECT 
        r.id AS review_id,
        p.id AS product_id,
        p.name AS product_name,
        r.rating,
        r.review_text,
        r.last_updated
    FROM public.review r
    JOIN public.product p ON r.product_id = p.id
    WHERE r.member_id = p_member_id
    ORDER BY r.last_updated DESC;
END;
$$;


--
-- TOC entry 247 (class 1255 OID 121992)
-- Name: get_sale_order_summary(date, date, character varying, character, character varying, character varying, character varying); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_sale_order_summary(p_start_date date DEFAULT NULL::date, p_end_date date DEFAULT NULL::date, p_product_type character varying DEFAULT NULL::character varying, p_gender character DEFAULT NULL::bpchar, p_status character varying DEFAULT NULL::character varying, p_age_group character varying DEFAULT NULL::character varying, p_sort_by character varying DEFAULT 'date_desc'::character varying) RETURNS TABLE(order_id integer, order_datetime timestamp without time zone, customer_name character varying, gender character, age integer, product_name character varying, category character varying, quantity numeric, unit_price numeric, total_amount numeric, status character varying, summary_total_orders bigint, summary_total_revenue numeric, summary_total_customers bigint, summary_avg_order_value numeric)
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


--
-- TOC entry 248 (class 1255 OID 122076)
-- Name: get_sales_analytics(date, date, character varying, character, character varying, character varying, character varying, character varying); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_sales_analytics(p_start_date date DEFAULT NULL::date, p_end_date date DEFAULT NULL::date, p_product_type character varying DEFAULT NULL::character varying, p_gender character DEFAULT NULL::bpchar, p_status character varying DEFAULT NULL::character varying, p_age_group character varying DEFAULT NULL::character varying, p_group_by character varying DEFAULT 'product'::character varying, p_sort_by character varying DEFAULT 'revenue_desc'::character varying) RETURNS TABLE(group_label character varying, order_count bigint, total_quantity numeric, total_spending numeric, average_order_value numeric)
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


--
-- TOC entry 252 (class 1255 OID 121813)
-- Name: update_review(integer, integer, integer, text); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.update_review(IN p_review_id integer, IN p_member_id integer, IN p_rating integer, IN p_review_text text)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_owner_id INTEGER;
BEGIN
    IF p_rating IS NULL OR p_rating < 1 OR p_rating > 5 THEN
        RAISE EXCEPTION 'Rating must be between 1 and 5.';
    END IF;

    IF p_review_text IS NULL OR LENGTH(TRIM(p_review_text)) = 0 THEN
        RAISE EXCEPTION 'Review text cannot be empty.';
    END IF;

    SELECT member_id INTO v_owner_id FROM public.review WHERE id = p_review_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Review ID % does not exist.', p_review_id;
    END IF;

    IF v_owner_id <> p_member_id THEN
        RAISE EXCEPTION 'Unauthorized: You can only update your own reviews.';
    END IF;

    UPDATE public.review
    SET rating = p_rating,
        review_text = TRIM(p_review_text),
        last_updated = NOW()
    WHERE id = p_review_id;
END;
$$;


--
-- TOC entry 232 (class 1259 OID 122108)
-- Name: comment; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.comment (
    id integer NOT NULL,
    review_id integer NOT NULL,
    member_id integer NOT NULL,
    parent_comment_id integer,
    comment_text text NOT NULL,
    created_at timestamp without time zone DEFAULT now() NOT NULL,
    CONSTRAINT comment_comment_text_check CHECK ((length(TRIM(BOTH FROM comment_text)) > 0))
);


--
-- TOC entry 231 (class 1259 OID 122107)
-- Name: comment_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.comment_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5094 (class 0 OID 0)
-- Dependencies: 231
-- Name: comment_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.comment_id_seq OWNED BY public.comment.id;


--
-- TOC entry 222 (class 1259 OID 122002)
-- Name: member; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.member (
    id integer NOT NULL,
    username character varying(50) NOT NULL,
    email character varying(50) NOT NULL,
    dob date NOT NULL,
    password character varying(255) NOT NULL,
    role integer NOT NULL,
    gender character(1) NOT NULL
);


--
-- TOC entry 221 (class 1259 OID 122001)
-- Name: member_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.member_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5095 (class 0 OID 0)
-- Dependencies: 221
-- Name: member_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.member_id_seq OWNED BY public.member.id;


--
-- TOC entry 220 (class 1259 OID 121994)
-- Name: member_role; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.member_role (
    id integer NOT NULL,
    name character varying(25)
);


--
-- TOC entry 219 (class 1259 OID 121993)
-- Name: member_role_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.member_role_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5096 (class 0 OID 0)
-- Dependencies: 219
-- Name: member_role_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.member_role_id_seq OWNED BY public.member_role.id;


--
-- TOC entry 224 (class 1259 OID 122025)
-- Name: product; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.product (
    id integer NOT NULL,
    name character varying(255),
    description text,
    unit_price numeric NOT NULL,
    stock_quantity numeric DEFAULT 0 NOT NULL,
    country character varying(100),
    product_type character varying(50),
    image_url character varying(255) DEFAULT '/images/product.png'::character varying,
    manufactured_on timestamp without time zone
);


--
-- TOC entry 223 (class 1259 OID 122024)
-- Name: product_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.product_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5097 (class 0 OID 0)
-- Dependencies: 223
-- Name: product_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.product_id_seq OWNED BY public.product.id;


--
-- TOC entry 230 (class 1259 OID 122078)
-- Name: review; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.review (
    id integer NOT NULL,
    member_id integer NOT NULL,
    product_id integer NOT NULL,
    rating integer NOT NULL,
    review_text text NOT NULL,
    last_updated timestamp without time zone DEFAULT now() NOT NULL,
    CONSTRAINT review_rating_check CHECK (((rating >= 1) AND (rating <= 5))),
    CONSTRAINT review_review_text_check CHECK ((length(TRIM(BOTH FROM review_text)) > 0))
);


--
-- TOC entry 229 (class 1259 OID 122077)
-- Name: review_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.review_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5098 (class 0 OID 0)
-- Dependencies: 229
-- Name: review_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.review_id_seq OWNED BY public.review.id;


--
-- TOC entry 226 (class 1259 OID 122039)
-- Name: sale_order; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.sale_order (
    id integer NOT NULL,
    member_id integer,
    order_datetime timestamp without time zone NOT NULL,
    status character varying(10)
);


--
-- TOC entry 225 (class 1259 OID 122038)
-- Name: sale_order_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.sale_order_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5099 (class 0 OID 0)
-- Dependencies: 225
-- Name: sale_order_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.sale_order_id_seq OWNED BY public.sale_order.id;


--
-- TOC entry 228 (class 1259 OID 122053)
-- Name: sale_order_item; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.sale_order_item (
    id integer NOT NULL,
    sale_order_id integer NOT NULL,
    product_id integer NOT NULL,
    quantity numeric NOT NULL
);


--
-- TOC entry 227 (class 1259 OID 122052)
-- Name: sale_order_item_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.sale_order_item_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5100 (class 0 OID 0)
-- Dependencies: 227
-- Name: sale_order_item_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.sale_order_item_id_seq OWNED BY public.sale_order_item.id;


--
-- TOC entry 4904 (class 2604 OID 122111)
-- Name: comment id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.comment ALTER COLUMN id SET DEFAULT nextval('public.comment_id_seq'::regclass);


--
-- TOC entry 4896 (class 2604 OID 122005)
-- Name: member id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member ALTER COLUMN id SET DEFAULT nextval('public.member_id_seq'::regclass);


--
-- TOC entry 4895 (class 2604 OID 121997)
-- Name: member_role id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member_role ALTER COLUMN id SET DEFAULT nextval('public.member_role_id_seq'::regclass);


--
-- TOC entry 4897 (class 2604 OID 122028)
-- Name: product id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.product ALTER COLUMN id SET DEFAULT nextval('public.product_id_seq'::regclass);


--
-- TOC entry 4902 (class 2604 OID 122081)
-- Name: review id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.review ALTER COLUMN id SET DEFAULT nextval('public.review_id_seq'::regclass);


--
-- TOC entry 4900 (class 2604 OID 122042)
-- Name: sale_order id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order ALTER COLUMN id SET DEFAULT nextval('public.sale_order_id_seq'::regclass);


--
-- TOC entry 4901 (class 2604 OID 122056)
-- Name: sale_order_item id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order_item ALTER COLUMN id SET DEFAULT nextval('public.sale_order_item_id_seq'::regclass);


--
-- TOC entry 4930 (class 2606 OID 122122)
-- Name: comment comment_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.comment
    ADD CONSTRAINT comment_pkey PRIMARY KEY (id);


--
-- TOC entry 4912 (class 2606 OID 122018)
-- Name: member member_email_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member
    ADD CONSTRAINT member_email_key UNIQUE (email);


--
-- TOC entry 4914 (class 2606 OID 122014)
-- Name: member member_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member
    ADD CONSTRAINT member_pkey PRIMARY KEY (id);


--
-- TOC entry 4910 (class 2606 OID 122000)
-- Name: member_role member_role_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member_role
    ADD CONSTRAINT member_role_pkey PRIMARY KEY (id);


--
-- TOC entry 4916 (class 2606 OID 122016)
-- Name: member member_username_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member
    ADD CONSTRAINT member_username_key UNIQUE (username);


--
-- TOC entry 4918 (class 2606 OID 122037)
-- Name: product product_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.product
    ADD CONSTRAINT product_pkey PRIMARY KEY (id);


--
-- TOC entry 4926 (class 2606 OID 122094)
-- Name: review review_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.review
    ADD CONSTRAINT review_pkey PRIMARY KEY (id);


--
-- TOC entry 4922 (class 2606 OID 122064)
-- Name: sale_order_item sale_order_item_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order_item
    ADD CONSTRAINT sale_order_item_pkey PRIMARY KEY (id);


--
-- TOC entry 4920 (class 2606 OID 122046)
-- Name: sale_order sale_order_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order
    ADD CONSTRAINT sale_order_pkey PRIMARY KEY (id);


--
-- TOC entry 4928 (class 2606 OID 122096)
-- Name: review uq_member_product_review; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.review
    ADD CONSTRAINT uq_member_product_review UNIQUE (member_id, product_id);


--
-- TOC entry 4931 (class 1259 OID 122141)
-- Name: idx_comment_parent_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_comment_parent_id ON public.comment USING btree (parent_comment_id);


--
-- TOC entry 4932 (class 1259 OID 122140)
-- Name: idx_comment_review_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_comment_review_id ON public.comment USING btree (review_id);


--
-- TOC entry 4923 (class 1259 OID 122139)
-- Name: idx_review_member_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_review_member_id ON public.review USING btree (member_id);


--
-- TOC entry 4924 (class 1259 OID 122138)
-- Name: idx_review_product_id; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_review_product_id ON public.review USING btree (product_id);


--
-- TOC entry 4939 (class 2606 OID 122128)
-- Name: comment comment_member_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.comment
    ADD CONSTRAINT comment_member_id_fkey FOREIGN KEY (member_id) REFERENCES public.member(id) ON DELETE CASCADE;


--
-- TOC entry 4940 (class 2606 OID 122133)
-- Name: comment comment_parent_comment_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.comment
    ADD CONSTRAINT comment_parent_comment_id_fkey FOREIGN KEY (parent_comment_id) REFERENCES public.comment(id) ON DELETE CASCADE;


--
-- TOC entry 4941 (class 2606 OID 122123)
-- Name: comment comment_review_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.comment
    ADD CONSTRAINT comment_review_id_fkey FOREIGN KEY (review_id) REFERENCES public.review(id) ON DELETE CASCADE;


--
-- TOC entry 4933 (class 2606 OID 122019)
-- Name: member fk_member_role_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member
    ADD CONSTRAINT fk_member_role_id FOREIGN KEY (role) REFERENCES public.member_role(id);


--
-- TOC entry 4935 (class 2606 OID 122070)
-- Name: sale_order_item fk_sale_order_item_product; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order_item
    ADD CONSTRAINT fk_sale_order_item_product FOREIGN KEY (product_id) REFERENCES public.product(id);


--
-- TOC entry 4936 (class 2606 OID 122065)
-- Name: sale_order_item fk_sale_order_item_sale_order; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order_item
    ADD CONSTRAINT fk_sale_order_item_sale_order FOREIGN KEY (sale_order_id) REFERENCES public.sale_order(id);


--
-- TOC entry 4934 (class 2606 OID 122047)
-- Name: sale_order fk_sale_order_member; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order
    ADD CONSTRAINT fk_sale_order_member FOREIGN KEY (member_id) REFERENCES public.member(id);


--
-- TOC entry 4937 (class 2606 OID 122097)
-- Name: review review_member_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.review
    ADD CONSTRAINT review_member_id_fkey FOREIGN KEY (member_id) REFERENCES public.member(id) ON DELETE CASCADE;


--
-- TOC entry 4938 (class 2606 OID 122102)
-- Name: review review_product_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.review
    ADD CONSTRAINT review_product_id_fkey FOREIGN KEY (product_id) REFERENCES public.product(id) ON DELETE CASCADE;


-- Completed on 2027-01-02 23:41:51

--
-- PostgreSQL database dump complete
--

\unrestrict tJ3tXpfGAr3hIFsDtSKOhm1hHMkM7UtIFOv7Igp4ahAUzkhKzylBpPiYObAQh8k

