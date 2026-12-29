-- Create Review
CREATE OR REPLACE PROCEDURE public.create_review(
    p_member_id INTEGER,
    p_product_id INTEGER,
    p_rating INTEGER,
    p_review_text TEXT
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_has_completed_order BOOLEAN;
BEGIN
    -- Validate inputs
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

-- Update Review
CREATE OR REPLACE PROCEDURE public.update_review(
    p_review_id INTEGER,
    p_member_id INTEGER,
    p_rating INTEGER,
    p_review_text TEXT
)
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

--Delete Review (cascades to delete all related comments)
CREATE OR REPLACE PROCEDURE public.delete_review(
    p_review_id INTEGER,
    p_member_id INTEGER
)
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

-- Retrieve all reviews of a member
CREATE OR REPLACE FUNCTION public.get_reviews(
    p_member_id INTEGER
)
RETURNS TABLE (
    review_id INTEGER,
    product_id INTEGER,
    product_name VARCHAR(255),
    rating INTEGER,
    review_text TEXT,
    last_updated TIMESTAMP WITHOUT TIME ZONE
)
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