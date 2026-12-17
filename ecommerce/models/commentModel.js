const { query } = require("../config/database");

const createComment = (reviewId, memberId, text, parentId = null) =>
  query("CALL public.create_comment($1, $2, $3, $4)", [reviewId, memberId, text, parentId]);

const getComments = async (reviewId) => {
  const result = await query("SELECT * FROM public.get_comments($1)", [reviewId]);
  return result.rows;
};

const deleteComment = (commentId, memberId) =>
  query("CALL public.delete_comment($1, $2)", [commentId, memberId]);

module.exports = { createComment, getComments, deleteComment };
