
const token = localStorage.getItem("token");

function reviewValue(review, camelCase, snakeCase) {
  return review[camelCase] ?? review[snakeCase];
}

const PAGES = {
  create: { title: "Create Review", subtitle: "Share your experience with this product." },
  all:    { title: "Retrieve All My Reviews", subtitle: "Every review you have written." },
  update: { title: "Update Review", subtitle: "Change the rating or text of one of your reviews." },
  delete: { title: "Delete Review", subtitle: "Remove one of your reviews." },
};

function getMode() {
  const path = window.location.pathname.replace(/\/+$/, "");
  if (path.endsWith("/review/create")) return "create";
  if (path.endsWith("/review/update")) return "update";
  if (path.endsWith("/review/delete")) return "delete";
  return "all"; // /review/retrieve/all and plain /review
}

document.addEventListener("DOMContentLoaded", () => {
  if (!token) { window.location.href = "/auth/login"; return; }
  document.getElementById("navUsername").textContent = localStorage.getItem("username") || "User";

  const mode = getMode();
  document.getElementById("pageTitle").textContent = PAGES[mode].title;
  document.getElementById("pageSubtitle").textContent = PAGES[mode].subtitle;
  document.getElementById(`${mode}Section`).classList.remove("hidden");

  if (mode === "create") initCreate();
  else if (mode === "update") initUpdate();
  else if (mode === "delete") initDelete();
  else loadMemberReviews();
});

// ---------- shared helpers ----------

async function request(url, options = {}) {
  const response = await fetch(url, {
    ...options,
    headers: { ...(options.headers || {}), Authorization: `Bearer ${token}` },
  });
  const data = await response.json().catch(() => ({})); // e.g. an HTML 404 page is not JSON
  if (response.status === 401 || (response.status === 403 && /token/i.test(data.message || ""))) {
    logout(); // missing / expired token
    throw new Error("Please log in again.");
  }
  if (!response.ok) throw new Error(data.message || "The request could not be completed.");
  return data;
}

// Empty input -> null so the database sees "missing", not an empty string.
function valueOrNull(id) {
  const v = document.getElementById(id).value.trim();
  return v === "" ? null : v;
}

function goToMyReviewsSoon() {
  setTimeout(() => { window.location.href = "/review/retrieve/all"; }, 1200);
}

function showMessage(message, isError = false) {
  const el = document.getElementById("message");
  el.textContent = message; // textContent: never interpreted as HTML
  el.className = `message ${isError ? "error" : "success"}`;
}

function escapeHtml(value) {
  return String(value ?? "").replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));
}

function renderStars(rating) {
  const n = Math.max(0, Math.min(5, Number(rating) || 0));
  return `<span class="stars" title="${n} out of 5">${"★".repeat(n)}</span>`;
}

function formatDateTime(value) {
  const d = value ? new Date(value) : null;
  return d && !Number.isNaN(d.getTime()) ? d.toLocaleString("en-US") : "-";
}

function logout() { localStorage.clear(); window.location.href = "/auth/login"; }

// ---------- /review/create ----------

function initCreate() {
  const productId = localStorage.getItem("selectedProductId");
  const productName = localStorage.getItem("selectedProductName");
  if (productId) document.getElementById("createProductId").value = productId;
  if (productName) document.getElementById("createTitle").textContent = `Create Review for ${productName}`;
  document.getElementById("createForm").addEventListener("submit", createReview);
}

async function createReview(event) {
  event.preventDefault();
  try {
    const data = await request("/api/review/create", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        productId: valueOrNull("createProductId"),
        rating: valueOrNull("createRating"),
        reviewText: document.getElementById("createText").value,
      }),
    });
    showMessage(data.message || "Review created.");
    event.target.reset();
    goToMyReviewsSoon();
  } catch (error) { showMessage(error.message, true); }
}

// ---------- /review/retrieve/all ----------

async function loadMemberReviews() {
  const list = document.getElementById("reviews");
  try {
    const data = await request("/api/review/member");
    const reviews = data.reviews || [];
    list.innerHTML = reviews.map((r) => `
      <article class="review-item">
        <h3>Review ID: ${Number(reviewValue(r, "reviewId", "review_id"))}</h3>
        <p><strong>Product Name:</strong> ${escapeHtml(reviewValue(r, "productName", "product_name"))}</p>
        <p><strong>Rating:</strong> ${renderStars(r.rating)}</p>
        <p><strong>Review Text:</strong> ${escapeHtml(reviewValue(r, "reviewText", "review_text"))}</p>
        <p class="review-meta">Last Updated: ${escapeHtml(formatDateTime(reviewValue(r, "lastUpdated", "last_updated")))}</p>
        <div class="review-actions">
          <a class="btn-link" href="/review/update?id=${Number(reviewValue(r, "reviewId", "review_id"))}">Update</a>
          <a class="btn-link btn-link-danger" href="/review/delete?id=${Number(reviewValue(r, "reviewId", "review_id"))}">Delete</a>
        </div>
      </article>`).join("") || "<p>You have not created any reviews yet.</p>";
  } catch (error) { list.textContent = error.message; }
}

// ---------- /review/update ----------

function initUpdate() {
  const id = new URLSearchParams(window.location.search).get("id");
  if (id) document.getElementById("updateId").value = id;
  document.getElementById("updateForm").addEventListener("submit", updateReview);
}

async function updateReview(event) {
  event.preventDefault();
  // An empty id would make the URL /api/review/ (no such route), so send 0 and let the
  // database answer "Review ID 0 does not exist."
  const id = encodeURIComponent(document.getElementById("updateId").value.trim() || "0");
  try {
    const data = await request(`/api/review/${id}`, {
      method: "PUT",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        rating: valueOrNull("updateRating"),
        reviewText: document.getElementById("updateText").value,
      }),
    });
    showMessage(data.message || "Review updated.");
    goToMyReviewsSoon();
  } catch (error) { showMessage(error.message, true); }
}

// ---------- /review/delete ----------

function initDelete() {
  const id = new URLSearchParams(window.location.search).get("id");
  if (id) document.getElementById("deleteId").value = id;
  document.getElementById("deleteForm").addEventListener("submit", deleteReview);
}

async function deleteReview(event) {
  event.preventDefault();
  if (!window.confirm("Delete this review and all of its comments?")) return;
  const id = encodeURIComponent(document.getElementById("deleteId").value.trim() || "0");
  try {
    const data = await request(`/api/review/${id}`, { method: "DELETE" });
    showMessage(data.message || "Review deleted.");
    goToMyReviewsSoon();
  } catch (error) { showMessage(error.message, true); }
}
