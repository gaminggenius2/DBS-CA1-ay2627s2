const express = require("express");
const router = express.Router();
const { verifyToken, verifyAdmin } = require("../middleware/auth");
const adminController = require("../controllers/adminController");

router.get("/sales-order-summary", verifyToken, verifyAdmin, adminController.getSalesOrderSummary);

module.exports = router;
