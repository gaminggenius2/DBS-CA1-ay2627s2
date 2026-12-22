let allProducts = [];

document.addEventListener("DOMContentLoaded", () => {
  const username = localStorage.getItem("username") || "User";
  document.getElementById("navUsername").textContent = username;

  const token = localStorage.getItem("token");
  if (!token) {
    window.location.href = "/auth/login";
    return;
  }
  loadProducts();
});
// =============================================================
// TODO: Implement this function to create a comment
// This function should:
// 1. Read the review ID and comment text from the form
// 2. Send a POST request to /api/comment/create
// 3. Display a success or error message
async function createComment(reviewId, parentCommentId = null, text = null, productId = null) {
  const commentText = text ?? window.prompt(parentCommentId ? "Reply to this comment:" : "Add a comment:");
  if (!commentText || !commentText.trim()) return;
  try {
    const response = await fetch("/api/comment/create", {
      method: "POST",
      headers: { "Content-Type": "application/json", Authorization: `Bearer ${localStorage.getItem("token")}` },
      body: JSON.stringify({ reviewId, commentText: commentText.trim(), parentCommentId }),
    });
    const data = await response.json();
    if (!response.ok) throw new Error(data.message || "Unable to create comment.");
    if (productId) await loadReviewsForProduct(productId, true);
  } catch (error) {
    showError(error.message);
  }
}

async function deleteComment(commentId, productId) {
  if (!window.confirm("Delete this comment?")) return;
  try {
    const response = await fetch(`/api/comment/${commentId}`, {
      method: "DELETE",
      headers: { Authorization: `Bearer ${localStorage.getItem("token")}` },
    });
    const data = await response.json();
    if (!response.ok) throw new Error(data.message || "Unable to delete comment.");
    await loadReviewsForProduct(productId);
  } catch (error) {
    showError(error.message);
  }
}

async function loadProducts() {
  const token = localStorage.getItem("token");
  try {
    const res = await fetch("/api/product/retrieve/all", {
      headers: { Authorization: `Bearer ${token}` },
    });
    const data = await res.json();
    if (data.success) {
      allProducts = data.products;
      renderProducts(allProducts);
    } else {
      showError(data.message);
    }
  } catch (err) {
    showError("Failed to load products. Please try again.");
  }
}

function renderProducts(products) {
  const grid = document.getElementById("productGrid");
  const countEl = document.getElementById("productCount");

  countEl.textContent = `Showing ${products.length} product${products.length !== 1 ? "s" : ""}`;

  if (products.length === 0) {
    grid.innerHTML = `
      <div class="no-results">
        <div class="no-results-icon">🔍</div>
        <h3>No products found</h3>
        <p>Try adjusting your search or filter.</p>
      </div>`;
    return;
  }

  grid.innerHTML = products.map((p) => {
    const stockClass = p.stockQuantity === 0 ? "out" : p.stockQuantity < 20 ? "low" : "";
    const stockLabel = p.stockQuantity === 0 ? "Out of Stock" : `${p.stockQuantity} in stock`;
    return `
      <div class="product-card">
        <div class="product-image-wrapper">
          <div class="product-image-placeholder">🍶</div>
          <span class="product-type-badge">${p.productType || "Bottle"}</span>
        </div>
        <div class="product-body">
          <div class="product-name">${p.name}</div>
          <div class="product-description">${p.description || "No description available."}</div>
          <div class="product-country">🌏 Made in ${p.country || "N/A"}</div>
          <div class="product-meta">
            <span class="product-price">S$${parseFloat(p.unitPrice).toFixed(2)}</span>
            <span class="product-stock ${stockClass}">${stockLabel}</span>
          </div>
          <div class="review-actions">
          <button class="btn-review" onclick="goToReview(${p.id}, '${encodeURIComponent(p.name)}', 'create')">
            ✍️ Write a Review
          </button>
          <button class="btn-view-review" onclick="goToReview(${p.id}, '${encodeURIComponent(p.name)}', 'mine')">View My Review</button>
          </div>
          <div class="product-reviews" id="reviews-${p.id}"><p>Loading reviews...</p></div>
        </div>
      </div>`;
  }).join("");
  products.forEach((product) => loadReviewsForProduct(product.id));
}

async function loadReviewsForProduct(productId, refresh = false) {
  const target = document.getElementById(`reviews-${productId}`);
  if (!target) return;
  try {
    const response = await fetch(`/api/product/retrieve/${productId}`, {
      headers: { Authorization: `Bearer ${localStorage.getItem("token")}` },
    });
    const data = await response.json();
    if (!response.ok) throw new Error(data.message || "Unable to load reviews.");
    target.innerHTML = renderReviews(data.reviews || [], productId);
  } catch (error) {
    target.innerHTML = `<p class="review-error">${escapeHtml(error.message)}</p>`;
  }
}

function renderReviews(reviews, productId) {
  if (!reviews.length) return "<p class=\"no-reviews\">No reviews yet.</p>";
  return `<h4>Reviews and comments</h4>${reviews.map((review) => {
    const comments = (review.comments || []).map((comment) => {
      const ownComment = Number(comment.memberId) === Number(localStorage.getItem("memberId"));
      return `<div class="review-comment" style="margin-left:${Math.min(Number(comment.depth || 0), 4) * 16}px">
        <strong>${escapeHtml(comment.username || "Member")}</strong>: ${escapeHtml(comment.commentText)}
        <button type="button" onclick="createComment(${review.id}, ${comment.commentId}, null, ${productId})">Reply</button>
        ${ownComment ? `<button type="button" onclick="deleteComment(${comment.commentId}, ${productId})">Delete</button>` : ""}
      </div>`;
    }).join("");
    return `<article class="product-review"><strong>${escapeHtml(review.memberUsername || "Member")}</strong> - ${review.rating}/5
      <p>${escapeHtml(review.reviewText)}</p>
      <div class="review-comments">${comments || "<em>No comments yet.</em>"}</div>
      <button type="button" onclick="createComment(${review.id}, null, null, ${productId})">Add comment</button>
    </article>`;
  }).join("")}`;
}

function escapeHtml(value) {
  return String(value ?? "").replace(/[&<>"']/g, (char) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[char]));
}

function filterProducts() {
  const search = document.getElementById("searchInput").value.toLowerCase();
  const category = document.getElementById("categoryFilter").value;
  const sort = document.getElementById("sortFilter").value;

  let filtered = allProducts.filter((p) => {
    const matchSearch =
      p.name.toLowerCase().includes(search) ||
      (p.description && p.description.toLowerCase().includes(search));
    const matchCategory = !category || p.productType === category;
    return matchSearch && matchCategory;
  });

  if (sort === "price-asc") filtered.sort((a, b) => a.unitPrice - b.unitPrice);
  else if (sort === "price-desc") filtered.sort((a, b) => b.unitPrice - a.unitPrice);
  else if (sort === "name-asc") filtered.sort((a, b) => a.name.localeCompare(b.name));

  renderProducts(filtered);
}

function goToReview(productId, productName, mode = "create") {
  localStorage.setItem("selectedProductId", productId);
  localStorage.setItem("selectedProductName", decodeURIComponent(productName));
  window.location.href = `/review?mode=${mode}`;
}

function logout() {
  localStorage.clear();
  window.location.href = "/auth/login";
}

function showError(msg) {
  const el = document.getElementById("message");
  el.textContent = msg;
  el.className = "message error";
}
