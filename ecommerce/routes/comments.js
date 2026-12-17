const express = require("express");
const router = express.Router();
const { verifyToken } = require("../middleware/auth");
const controller = require("../controllers/commentController");

router.post("/create", verifyToken, controller.create);
router.get("/review/:reviewId", verifyToken, controller.retrieve);
router.delete("/:id", verifyToken, controller.remove);

module.exports = router;
