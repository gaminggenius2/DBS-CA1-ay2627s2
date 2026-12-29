-- Create Comment 
CREATE OR REPLACE PROCEDURE public.create_comment(
    p_review_id INTEGER,
    p_member_id INTEGER,
    p_comment_text TEXT,
    p_parent_comment_id INTEGER DEFAULT NULL
)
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

-- Retrieve Multiple Comments 
CREATE OR REPLACE FUNCTION public.get_comments(
    p_review_id INTEGER
)
RETURNS TABLE (
    comment_id INTEGER,
    review_id INTEGER,
    member_id INTEGER,
    username VARCHAR(50),
    parent_comment_id INTEGER,
    comment_text TEXT,
    created_at TIMESTAMP WITHOUT TIME ZONE,
    depth INTEGER,
    sort_path INTEGER[]
)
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

-- Delete Single Comment
CREATE OR REPLACE PROCEDURE public.delete_comment(
    p_comment_id INTEGER,
    p_member_id INTEGER
)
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
