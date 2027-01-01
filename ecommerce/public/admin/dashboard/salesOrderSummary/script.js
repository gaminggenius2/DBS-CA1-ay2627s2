document.addEventListener("DOMContentLoaded", () => {
  const token = localStorage.getItem("token");
  const role = localStorage.getItem("role");

  // Redirect non-admins away
  if (!token || parseInt(role) !== 1) {
    window.location.href = "/auth/login";
    return;
  }

  const username = localStorage.getItem("username") || "Admin";
  document.getElementById("navUsername").textContent = username;

  // Set default date range: last 6 months to today
  const today = new Date();
  const sixMonthsAgo = new Date();
  sixMonthsAgo.setMonth(today.getMonth() - 6);

  document.getElementById("endDate").value = formatDate(today);
  document.getElementById("startDate").value = formatDate(sixMonthsAgo);

  document.getElementById("reportType").addEventListener("change", configureReportView);
  configureReportView();
});

function formatDate(date) {
  return date.toISOString().split("T")[0];
}

function configureReportView() {
  const reportType = document.getElementById("reportType").value;
  const sortBy = document.getElementById("sortBy");
  const currentValue = sortBy.value;

  const detailOptions = [
    ["date_desc", "Order Date (Latest First)"],
    ["date_asc", "Order Date (Earliest First)"],
    ["amount_desc", "Total Amount (Highest First)"],
    ["amount_asc", "Total Amount (Lowest First)"],
    ["qty_desc", "Quantity (Highest First)"],
  ];
  const analyticsOptions = [
    ["orders_desc", "Number of Orders (Highest First)"],
    ["revenue_desc", "Total Spending (Highest First)"],
    ["average_desc", "Average Order Value (Highest First)"],
    ["quantity_desc", "Quantity (Highest First)"],
  ];
  const options = reportType === "details" ? detailOptions : analyticsOptions;
  const validValues = new Set(options.map(([value]) => value));
  const selectedValue = validValues.has(currentValue) ? currentValue : options[0][0];

  sortBy.innerHTML = options
    .map(([value, label]) => `<option value="${value}">${label}</option>`)
    .join("");
  sortBy.value = selectedValue;

  const headers = reportType === "details"
    ? ["Order ID", "Order Date", "Customer Name", "Gender", "Product Name", "Category", "Qty", "Unit Price", "Total Amount", "Status"]
    : ["Group", "Orders", "Quantity", "Total Spending", "Average Order Value"];
  document.querySelector("#summaryTable thead tr").innerHTML = headers
    .map((header) => `<th>${header}</th>`)
    .join("");
}

async function loadSummary() {
  const token = localStorage.getItem("token");
  const msgEl = document.getElementById("message");
  msgEl.className = "message hidden";

  // Read filter values from the form
  const startDate = document.getElementById("startDate").value;
  const endDate = document.getElementById("endDate").value;
  const productCategory = document.getElementById("productCategory").value;
  const sortBy = document.getElementById("sortBy").value;
  const gender = document.getElementById("genderFilter").value;
  const status = document.getElementById("statusFilter").value;
  const ageGroup = document.getElementById("ageGroupFilter").value;
  const reportType = document.getElementById("reportType").value;

  if (reportType !== "details") {
    return loadAnalytics({ startDate, endDate, productCategory, gender, status, ageGroup, reportType, sortBy });
  }

  // Build query string parameters
  const params = new URLSearchParams();
  if (startDate) params.append("startDate", startDate);
  if (endDate) params.append("endDate", endDate);
  if (productCategory) params.append("productType", productCategory);
  if (sortBy) params.append("sortBy", sortBy);
  if (gender) params.append("gender", gender);
  if (status) params.append("status", status);
  if (ageGroup) params.append("ageGroup", ageGroup);

  try {
    const response = await fetch(`/api/admin/sales-order-summary?${params.toString()}`, {
      method: "GET",
      headers: {
        Authorization: `Bearer ${token}`,
        "Content-Type": "application/json",
      },
    });

    const data = await response.json();

    if (!response.ok) {
      throw new Error(data.error || data.message || "Failed to load sales order summary.");
    }

    const rows = data.summary || [];

    if (rows.length === 0) {
      clearTable();
      showMessage(msgEl, "No matching orders found for the selected filters.", "info");
      return;
    }

    renderTable(rows);
    updateStatCards(rows);
  } catch (err) {
    console.error("Error loading summary:", err);
    showMessage(msgEl, err.message, "error");
  }
}

async function loadAnalytics(filters) {
  const token = localStorage.getItem("token");
  const msgEl = document.getElementById("message");
  const params = new URLSearchParams({
    startDate: filters.startDate,
    endDate: filters.endDate,
    productType: filters.productCategory,
    gender: filters.gender,
    status: filters.status,
    ageGroup: filters.ageGroup,
    groupBy: filters.reportType,
    sortBy: filters.sortBy
  });

  try {
    const response = await fetch(`/api/admin/sales-analytics?${params}`, {
      headers: { Authorization: `Bearer ${token}` }
    });
    const data = await response.json();
    if (!response.ok) throw new Error(data.message || "Failed to load analytics.");
    renderAnalytics(data.analytics || []);
  } catch (err) {
    console.error("Error loading analytics:", err);
    showMessage(msgEl, err.message, "error");
  }
}

function renderAnalytics(rows) {
  const tbody = document.getElementById("summaryTableBody");
  const countEl = document.getElementById("resultCount");
  countEl.textContent = `${rows.length} group${rows.length === 1 ? "" : "s"} found`;
  tbody.innerHTML = rows.length ? rows.map((row) => `
    <tr>
      <td>${row.groupLabel || "-"}</td>
      <td>${row.orderCount ?? 0}</td>
      <td>${Number(row.totalQuantity || 0)}</td>
      <td>S$${Number(row.totalSpending || 0).toFixed(2)}</td>
      <td>S$${Number(row.averageOrderValue || 0).toFixed(2)}</td>
    </tr>`).join("") : `<tr><td colspan="10">No matching data found.</td></tr>`;

  ["statTotalOrders", "statTotalRevenue", "statTotalCustomers", "statAvgOrder"]
    .forEach((id) => { document.getElementById(id).textContent = "–"; });
}

function renderTable(rows) {
  const tbody = document.getElementById("summaryTableBody");
  const countEl = document.getElementById("resultCount");

  countEl.textContent = `${rows.length} record${rows.length === 1 ? "" : "s"} found`;

  tbody.innerHTML = rows
    .map((row) => {
      const parsedOrderDate = row.orderDatetime ? new Date(row.orderDatetime) : null;
      const orderDate = parsedOrderDate && !Number.isNaN(parsedOrderDate.getTime())
        ? parsedOrderDate.toLocaleDateString("en-SG", {
            day: "2-digit",
            month: "short",
            year: "numeric",
          })
        : "-";

      const genderLabel =
        row.gender === "M" ? "Male" : row.gender === "F" ? "Female" : row.gender || "-";

      const unitPrice = Number(row.unitPrice || 0).toFixed(2);
      const totalAmount = Number(row.totalAmount || 0).toFixed(2);

      return `
        <tr>
          <td>#${row.orderId ?? "-"}</td>
          <td>${orderDate}</td>
          <td>${row.customerName || "-"}</td>
          <td>${genderLabel}</td>
          <td>${row.productName || "-"}</td>
          <td><span class="badge category-badge">${row.category || "-"}</span></td>
          <td>${row.quantity ?? "-"}</td>
          <td>S$${unitPrice}</td>
          <td><strong>S$${totalAmount}</strong></td>
          <td><span class="badge status-${(row.status || "").toLowerCase()}">${row.status || "-"}</span></td>
        </tr>
      `;
    })
    .join("");
}

function updateStatCards(rows) {
  const first = rows[0] || {};
  const totalOrders = first.summaryTotalOrders ?? new Set(rows.map((r) => r.orderId)).size;
  const totalRevenue = first.summaryTotalRevenue ??
    rows.reduce((sum, r) => sum + Number(r.totalAmount || 0), 0);
  const totalCustomers = first.summaryTotalCustomers ?? new Set(rows.map((r) => r.customerName)).size;
  const avgOrder = first.summaryAvgOrderValue ??
    (totalOrders ? totalRevenue / totalOrders : 0);

  document.getElementById("statTotalOrders").textContent = totalOrders;
  document.getElementById("statTotalRevenue").textContent = `S$${Number(totalRevenue).toFixed(2)}`;
  document.getElementById("statTotalCustomers").textContent = totalCustomers;
  document.getElementById("statAvgOrder").textContent = `S$${Number(avgOrder).toFixed(2)}`;
}

function clearTable() {
  const tbody = document.getElementById("summaryTableBody");
  const countEl = document.getElementById("resultCount");
  countEl.textContent = "No data loaded";
  tbody.innerHTML = `
    <tr>
      <td colspan="10" class="table-placeholder">
        <div class="placeholder-content">
          <div class="placeholder-icon">📊</div>
          <p>Use the filters above and click <strong>Search</strong> to load data.</p>
        </div>
      </td>
    </tr>`;

  ["statTotalOrders", "statTotalRevenue", "statTotalCustomers", "statAvgOrder"]
    .forEach((id) => {
      document.getElementById(id).textContent = "–";
    });
}

function resetFilters() {
  const today = new Date();
  const sixMonthsAgo = new Date();
  sixMonthsAgo.setMonth(today.getMonth() - 6);

  document.getElementById("startDate").value = formatDate(sixMonthsAgo);
  document.getElementById("endDate").value = formatDate(today);
  document.getElementById("productCategory").value = "";
  document.getElementById("sortBy").value = "date_desc";
  document.getElementById("genderFilter").value = "";
  document.getElementById("statusFilter").value = "";
  document.getElementById("ageGroupFilter").value = "";
  document.getElementById("reportType").value = "details";
  configureReportView();

  clearTable();
  document.getElementById("message").className = "message hidden";
}

function exportCSV() {
  const table = document.getElementById("summaryTable");
  const rows = [...table.querySelectorAll("tr")];
  if (rows.length <= 1 || document.querySelector("#summaryTableBody .table-placeholder")) {
    alert("No data to export. Please search first.");
    return;
  }

  const csv = rows.map((row) => [...row.querySelectorAll("th,td")]
    .map((cell) => `"${cell.innerText.replace(/"/g, '""')}"`).join(","))
    .join("\n");
  const blob = new Blob([csv], { type: "text/csv;charset=utf-8;" });
  const url = URL.createObjectURL(blob);
  const link = document.createElement("a");
  link.href = url;
  link.download = "sales-order-summary.csv";
  link.click();
  URL.revokeObjectURL(url);
}

function showMessage(el, msg, type) {
  el.textContent = msg;
  el.className = `message ${type}`;
}

function logout() {
  localStorage.clear();
  window.location.href = "/auth/login";
}
