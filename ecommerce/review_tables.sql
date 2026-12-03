-- ============================================================
-- Adds the Review and Comment entities. Does NOT touch the 5 existing tables.
-- Safe to re-run: drops only the two new tables.
-- ============================================================


DROP TABLE IF EXISTS public.comment CASCADE;
DROP TABLE IF EXISTS public.review CASCADE;

-- ------------------------------------------------------------
-- REVIEW
-- One review per member per product (assumption A1).
-- Column names match what the starter productModel.js already selects:
--   id, rating, review_text, updated_at, member_id, product_id
-- ----------------------------------------------------------
-- 1. Review Table
CREATE TABLE public.review (
    id SERIAL PRIMARY KEY,
    member_id INTEGER NOT NULL REFERENCES public.member(id) ON DELETE CASCADE,
    product_id INTEGER NOT NULL REFERENCES public.product(id) ON DELETE CASCADE,
    rating INTEGER NOT NULL CHECK (rating >= 1 AND rating <= 5),
    review_text TEXT NOT NULL CHECK (LENGTH(TRIM(review_text)) > 0),
    last_updated TIMESTAMP WITHOUT TIME ZONE NOT NULL DEFAULT NOW(),
    CONSTRAINT uq_member_product_review UNIQUE (member_id, product_id)
);

-- 2. Comment Table (Supports nested replies via self-referencing FK)
CREATE TABLE public.comment (
    id SERIAL PRIMARY KEY,
    review_id INTEGER NOT NULL REFERENCES public.review(id) ON DELETE CASCADE,
    member_id INTEGER NOT NULL REFERENCES public.member(id) ON DELETE CASCADE,
    parent_comment_id INTEGER NULL REFERENCES public.comment(id) ON DELETE CASCADE,
    comment_text TEXT NOT NULL CHECK (LENGTH(TRIM(comment_text)) > 0),
    created_at TIMESTAMP WITHOUT TIME ZONE NOT NULL DEFAULT NOW()
);

-- Indexes for query performance
CREATE INDEX idx_review_product_id ON public.review(product_id);
CREATE INDEX idx_review_member_id ON public.review(member_id);
CREATE INDEX idx_comment_review_id ON public.comment(review_id);
CREATE INDEX idx_comment_parent_id ON public.comment(parent_comment_id);



--TESTING:
-- 1. View members and roles
-- SELECT m.id AS member_id, m.username, mr.name AS role
-- FROM public.member m
-- JOIN public.member_role mr ON m.role = mr.id
-- ORDER BY m.id;

-- -- 2. View completed orders and the products inside them
-- SELECT so.id AS order_id, so.member_id, m.username, so.status, soi.product_id, p.name AS product_name
-- FROM public.sale_order so
-- JOIN public.member m ON so.member_id = m.id
-- JOIN public.sale_order_item soi ON so.id = soi.sale_order_id
-- JOIN public.product p ON soi.product_id = p.id
-- ORDER BY so.id;