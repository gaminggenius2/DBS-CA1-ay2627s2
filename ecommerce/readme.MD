Test for functions:

find valid ids
SELECT so.id AS order_id, so.member_id, m.username, so.status, soi.product_id, p.name
FROM public.sale_order so
JOIN public.member m ON so.member_id = m.id
JOIN public.sale_order_item soi ON so.id = soi.sale_order_id
JOIN public.product p ON soi.product_id = p.id
ORDER BY so.id;
this will return  order_id, so.member_id, m.username, so.status, soi.product_id, p.name

create_review, get_reviews, update_review:
-- 1. Should FAIL ( order isn't COMPLETED)
CALL public.create_review(1, 2, 5, 'Should fail');

-- 2. Should SUCCEED (use a valid member_id + product_id from a COMPLETED order above)
CALL public.create_review(2, 1, 5, 'Great bottle!');

-- 3. Retrieve reviews for member 2
SELECT * FROM public.get_reviews(2);

-- 4. Should FAIL (wrong member trying to update review ID 1)
CALL public.update_review(1, 3, 2, 'Hacked update');

-- 5. Should SUCCEED (owner updating review ID 1)
CALL public.update_review(1, 2, 4, 'Updated text');

Test create_comment, get_comments, delete_comment, delete_review:

-- 1. Should FAIL (review author posting top-level comment on own review)
CALL public.create_comment(1, 2, 'Commenting on my own review', NULL);

-- 2. Should SUCCEED (another member posting top-level comment)
CALL public.create_comment(1, 3, 'Nice review!', NULL);

-- 3. Should SUCCEED (review author replying to comment ID 1)
CALL public.create_comment(1, 2, 'Thanks for replying!', 1);

-- 4. View nested tree output
SELECT * FROM public.get_comments(1);

-- 5. Test deleting a review cascades to comments
CALL public.delete_review(1, 2);
SELECT * FROM public.get_comments(1); -- Should now be empty