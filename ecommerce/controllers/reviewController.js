const reviewModel = require("../models/reviewModel");

const handleError = (res, err) => {
  console.error(err);
  res.status(err.code === "P0001" ? 400 : 500).json({ success: false, message: err.message });
};

const create = async (req, res) => {
  try {
    const { productId, rating, reviewText } = req.body;
    await reviewModel.create_review(req.user.id, productId, rating, reviewText);
    res.status(201).json({ success: true, message: "Review created." });
  } catch (err) { handleError(res, err); }
};

const retrieveByProduct = async (req, res) => {
  try { res.json({ success: true, reviews: await reviewModel.getProductReviews(req.params.productId) }); }
  catch (err) { handleError(res, err); }
};

const retrieveMine = async (req, res) => {
  try { res.json({ success: true, reviews: await reviewModel.getMemberReviews(req.user.id) }); }
  catch (err) { handleError(res, err); }
};

const update = async (req, res) => {
  try {
    const { rating, reviewText } = req.body;
    await reviewModel.update_review(req.params.id, req.user.id, rating, reviewText);
    res.json({ success: true, message: "Review updated." });
  } catch (err) { handleError(res, err); }
};

const remove = async (req, res) => {
  try {
    await reviewModel.delete_review(req.params.id, req.user.id);
    res.json({ success: true, message: "Review deleted." });
  } catch (err) { handleError(res, err); }
};

module.exports = { create, retrieveByProduct, retrieveMine, update, remove };
