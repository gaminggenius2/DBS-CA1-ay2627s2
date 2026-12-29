const express = require("express");
const router = express.Router();
const { verifyToken, verifyAdmin } = require("../middleware/auth");
const adminController = require("../controllers/adminController");

router.get("/sales-order-summary", verifyToken, verifyAdmin, adminController.getSalesOrderSummary);
router.get("/sales-analytics", verifyToken, verifyAdmin, adminController.getSalesAnalytics);

module.exports = router;
