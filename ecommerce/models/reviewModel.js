const { query } = require("../config/database");

const create_review = (memberId, productId, rating, text) =>
  query("CALL public.create_review($1, $2, $3, $4)", [memberId, productId, rating, text]);

const getProductReviews = async (productId) => {
  const result = await query(
    `SELECT r.id, r.member_id, r.product_id, r.rating, r.review_text, r.last_updated,
            m.username AS member_username
     FROM public.review r
     JOIN public.member m ON m.id = r.member_id
     WHERE r.product_id = $1
     ORDER BY r.last_updated DESC`,
    [productId]
  );
  return result.rows;
};

const getMemberReviews = async (memberId) => {
  const result = await query("SELECT * FROM public.get_reviews($1)", [memberId]);
  return result.rows;
};

const update_review = (reviewId, memberId, rating, text) =>
  query("CALL public.update_review($1, $2, $3, $4)", [reviewId, memberId, rating, text]);

const delete_review = (reviewId, memberId) =>
  query("CALL public.delete_review($1, $2)", [reviewId, memberId]);

module.exports = { create_review, getProductReviews, getMemberReviews, update_review, delete_review };
