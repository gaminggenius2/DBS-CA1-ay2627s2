const commentModel = require("../models/commentModel");

const handleError = (res, err) => {
  console.error(err);
  res.status(err.code === "P0001" ? 400 : 500).json({ success: false, message: err.message });
};

const create = async (req, res) => {
  try {
    const { reviewId, commentText, parentCommentId } = req.body;
    const numericReviewId = Number(reviewId);
    const numericParentCommentId = parentCommentId === null || parentCommentId === undefined
      ? null
      : Number(parentCommentId);

    if (!Number.isInteger(numericReviewId) ||
        (numericParentCommentId !== null && !Number.isInteger(numericParentCommentId))) {
      return res.status(400).json({ success: false, message: "A valid review ID and parent comment ID are required." });
    }

    await commentModel.createComment(
      numericReviewId,
      req.user.id,
      commentText,
      numericParentCommentId
    );
    res.status(201).json({ success: true, message: "Comment created." });
  } catch (err) { handleError(res, err); }
};

const retrieve = async (req, res) => {
  try { res.json({ success: true, comments: await commentModel.getComments(req.params.reviewId) }); }
  catch (err) { handleError(res, err); }
};

const remove = async (req, res) => {
  try {
    await commentModel.deleteComment(req.params.id, req.user.id);
    res.json({ success: true, message: "Comment deleted." });
  } catch (err) { handleError(res, err); }
};

module.exports = { create, retrieve, remove };
