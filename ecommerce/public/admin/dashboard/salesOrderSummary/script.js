// Basic instructions are provided to guide students.
// Students are required to implement any additional code deem necessary
// for their app to work.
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
});

function formatDate(date) {
  return date.toISOString().split("T")[0];
}

// =============================================================
// TODO: Implement this function to load the sales order summary
// This function should:
// 1. Read the filter values from the form
// 2. Send a GET request to the API endpoint with the filters
// 3. Display the results in the table 
// 4. Update the stat cards with the summary data
// =============================================================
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
    // Update this URL if your Express route uses a different path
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

    // Support both raw array or { summary: [...] } response shapes
    const rows = Array.isArray(data) ? data : data.summary || data.rows || [];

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

// =============================================================
// TODO: Implement this function to render the table
// This function should:
// 1. Accept an array of rows as a parameter
// 2. Loop through the rows and generate HTML table rows
// 3. Dispaly the rows in the table body
// =============================================================
function renderTable(rows) {
  const tbody = document.getElementById("summaryTableBody");
  const countEl = document.getElementById("resultCount");

  countEl.textContent = `${rows.length} record${rows.length === 1 ? "" : "s"} found`;

  tbody.innerHTML = rows
    .map((row) => {
      const orderDate = row.orderDatetime
        ? new Date(row.orderDatetime).toLocaleDateString("en-SG", {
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
          <td>#${row.orderId}</td>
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

// =============================================================
// TODO: Implement this function to update the stat cards
// This function should:
// 1. Accept an array of rows as a parameter
// 2. Calculate the total orders, total revenue, total customers
//    and average order value 
// 3. Display the values in the stat cards
// =============================================================
function updateStatCards(rows) {
  const first = rows[0] || {};
  const totalOrders = first.summaryTotalOrders ?? new Set(rows.map((r) => r.orderId)).size;
  const totalRevenue = first.summaryTotalRevenue ?? rows.reduce((sum, r) => sum + Number(r.totalAmount || 0), 0);
  const totalCustomers = first.summaryTotalCustomers ?? new Set(rows.map((r) => r.customerName)).size;
  const avgOrder = first.summaryAvgOrderValue ?? (totalOrders ? totalRevenue / totalOrders : 0);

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

  // Reset stat cards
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

  clearTable();
  document.getElementById("message").className = "message hidden";
}

// =============================================================
// TODO: Implement this function to export the table as CSV
// This function should:
// 1. Read the table rows from the HTML table
// 2. Convert the rows to CSV format
// 3. Trigger a file download
// =============================================================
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
