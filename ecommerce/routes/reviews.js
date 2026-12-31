const express = require("express");
const router = express.Router();
const { verifyToken } = require("../middleware/auth");
const controller = require("../controllers/reviewController");

router.post("/create", verifyToken, controller.create);
router.get("/member", verifyToken, controller.retrieveMine);
router.get("/product/:productId", verifyToken, controller.retrieveByProduct);
router.put("/:id", verifyToken, controller.update);
router.delete("/:id", verifyToken, controller.remove);

module.exports = router;
