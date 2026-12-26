const { query } = require("../config/database");

const SORT_VALUES = new Set([
  "date_desc", "date_asc", "amount_desc", "amount_asc", "qty_desc",
]);

const getSalesOrderSummary = async (req, res) => {
  const { startDate, endDate, productType, gender, status, ageGroup } = req.query;
  const sortBy = SORT_VALUES.has(req.query.sortBy) ? req.query.sortBy : "date_desc";

  try {
    const result = await query(
      `SELECT * FROM public.get_sale_order_summary($1::date, $2::date, $3, $4, $5, $6, $7)`,
      [startDate || null, endDate || null, productType || null, gender || null, status || null, ageGroup || null, sortBy]
    );
    res.json({ success: true, summary: result.rows });
  } catch (err) {
    console.error("Sales summary error:", err);
    res.status(500).json({ success: false, message: "Unable to load sales order summary." });
  }
};

const getSalesAnalytics = async (req, res) => {
  const { startDate, endDate, productType, gender, status, ageGroup } = req.query;
  const groupValues = new Set(["product", "member", "age_group"]);
  const sortValues = new Set(["orders_desc", "quantity_desc", "revenue_desc", "average_desc"]);
  const groupBy = groupValues.has(req.query.groupBy) ? req.query.groupBy : "product";
  const sortBy = sortValues.has(req.query.sortBy) ? req.query.sortBy : "revenue_desc";

  try {
    const result = await query(
      `SELECT * FROM public.get_sales_analytics($1::date, $2::date, $3, $4, $5, $6, $7, $8)`,
      [startDate || null, endDate || null, productType || null, gender || null,
        status || null, ageGroup || null, groupBy, sortBy]
    );
    res.json({ success: true, analytics: result.rows });
  } catch (err) {
    console.error("Sales analytics error:", err);
    res.status(500).json({ success: false, message: "Unable to load sales analytics." });
  }
};

module.exports = { getSalesOrderSummary, getSalesAnalytics };
