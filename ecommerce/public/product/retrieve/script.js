let allProducts = [];

function productValue(product, camelCase, snakeCase) {
  return product[camelCase] ?? product[snakeCase];
}

document.addEventListener("DOMContentLoaded", () => {
  const username = localStorage.getItem("username") || "User";
  document.getElementById("navUsername").textContent = username;

  const token = localStorage.getItem("token");
  if (!token) {
    window.location.href = "/auth/login";
    return;
  }

  const selectedProductId = new URLSearchParams(window.location.search).get("id");
  selectedProductId ? loadSingleProduct(selectedProductId) : loadProducts();
});

async function loadSingleProduct(productId) {
  try {
    const response = await fetch(`/api/product/retrieve/${encodeURIComponent(productId)}`, {
      headers: { Authorization: `Bearer ${localStorage.getItem("token")}` },
    });
    const data = await response.json();
    if (!response.ok) throw new Error(data.message || "Unable to load product.");

    document.querySelector(".page-header h1").textContent = data.product.name;
    document.querySelector(".page-header p").textContent = "Reviews and comments for this product";
    document.getElementById("searchInput").closest(".filter-bar").classList.add("hidden");
    document.getElementById("backToProducts").classList.remove("hidden");
    renderProducts([data.product], true);
  } catch (error) {
    showError(error.message);
  }
}

function viewProduct(productId) {
  window.location.href = `/product/retrieve?id=${encodeURIComponent(productId)}`;
}
function openCommentForm(reviewId, parentCommentId, productId, triggerButton) {
  const container = triggerButton.closest(".product-review")?.querySelector(".comment-form-container");
  if (!container) return;

  container.innerHTML = "";
  const form = document.createElement("form");
  form.className = "comment-form";

  const label = document.createElement("label");
  label.textContent = parentCommentId === null ? "Add your comment" : "Write your reply";

  const textarea = document.createElement("textarea");
  textarea.rows = 3;
  textarea.required = true;
  textarea.placeholder = "Enter your comment...";
  label.appendChild(textarea);

  const actions = document.createElement("div");
  actions.className = "comment-form-actions";

  const submitButton = document.createElement("button");
  submitButton.type = "submit";
  submitButton.textContent = parentCommentId === null ? "Post comment" : "Post reply";

  const cancelButton = document.createElement("button");
  cancelButton.type = "button";
  cancelButton.textContent = "Cancel";
  cancelButton.addEventListener("click", () => {
    container.innerHTML = "";
  });

  actions.append(submitButton, cancelButton);
  form.append(label, actions);
  container.appendChild(form);
  form.addEventListener("submit", async (event) => {
    event.preventDefault();
    await createComment(reviewId, parentCommentId, textarea.value, productId);
  });
  textarea.focus();
}

// Create a top-level comment or a reply, then reload the review's comments.
async function createComment(reviewId, parentCommentId, text, productId) {
  const trimmedText = text.trim();
  if (!trimmedText) {
    showError("Comment cannot be empty.");
    return;
  }

  // IDs can arrive as either camelCase or snake_case values from the API,
  // but the comment endpoint always needs a real numeric review ID.
  const numericReviewId = Number(reviewId);
  const numericParentCommentId = parentCommentId === null ? null : Number(parentCommentId);
  if (!Number.isInteger(numericReviewId) ||
      (numericParentCommentId !== null && !Number.isInteger(numericParentCommentId))) {
    showError("Unable to identify the review or comment. Please refresh and try again.");
    return;
  }

  const token = localStorage.getItem("token");
  if (!token) {
    window.location.href = "/auth/login";
    return;
  }

  try {
    const response = await fetch("/api/comment/create", {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${token}`,
      },
      body: JSON.stringify({
        reviewId: numericReviewId,
        commentText: trimmedText,
        parentCommentId: numericParentCommentId,
      }),
    });

    const data = await response.json().catch(() => ({}));
    if (!response.ok) throw new Error(data.message || "Unable to create comment.");

    showMessage(numericParentCommentId !== null ? "Reply added." : "Comment added.");
    if (productId !== null) await loadReviewsForProduct(productId);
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

function renderProducts(products, singleProduct = false) {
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
    const stockQuantity = Number(productValue(p, "stockQuantity", "stock_quantity") || 0);
    const productType = productValue(p, "productType", "product_type");
    const stockClass = stockQuantity === 0 ? "out" : stockQuantity < 20 ? "low" : "";
    const stockLabel = stockQuantity === 0 ? "Out of Stock" : `${stockQuantity} in stock`;
    return `
      <div class="product-card">
        <div class="product-image-wrapper">
          <div class="product-image-placeholder">🍶</div>
          <span class="product-type-badge">${escapeHtml(productType || "Bottle")}</span>
        </div>
        <div class="product-body">
          <div class="product-name">${escapeHtml(p.name)}</div>
          <div class="product-description">${escapeHtml(p.description || "No description available.")}</div>
          <div class="product-country">🌏 Made in ${escapeHtml(p.country || "N/A")}</div>
          <div class="product-meta">
            <span class="product-price">S$${Number(productValue(p, "unitPrice", "unit_price") || 0).toFixed(2)}</span>
            <span class="product-stock ${stockClass}">${stockLabel}</span>
          </div>
          <div class="review-actions">
          <button class="btn-review" onclick="goToReview(${p.id}, '${safeName(p.name)}', 'create')">
  ✍️ Write a Review
</button>
          <button class="btn-view-review" onclick="goToReview(${p.id}, '${safeName(p.name)}', 'mine')">View My Reviews</button>
          ${singleProduct ? "" : `<button class="btn-view-review" onclick="viewProduct(${p.id})">View Product Reviews</button>`}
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
    const reviewId = review.id ?? review.review_id;
    const reviewAuthorId = review.memberId ?? review.member_id;
    const currentMemberId = Number(localStorage.getItem("memberId"));
    const isReviewAuthor = Number(reviewAuthorId) === currentMemberId;
    const comments = (review.comments || []).map((comment) => {
      const commentId = comment.commentId ?? comment.comment_id;
      const memberId = comment.memberId ?? comment.member_id;
      const commentText = comment.commentText ?? comment.comment_text;
      const ownComment = Number(memberId) === currentMemberId;
      return `<div class="review-comment" style="margin-left:${Math.min(Number(comment.depth || 0), 4) * 16}px">
        <strong>${escapeHtml(comment.username || "Member")}</strong>: ${escapeHtml(commentText)}
        ${!isReviewAuthor || !ownComment ? `<button type="button" onclick="openCommentForm(${reviewId}, ${commentId}, ${productId}, this)">Reply</button>` : ""}
        ${ownComment ? `<button type="button" onclick="deleteComment(${commentId}, ${productId})">Delete</button>` : ""}
      </div>`;
    }).join("");
    const memberUsername = review.memberUsername ?? review.member_username;
    const reviewText = review.reviewText ?? review.review_text;
    const lastUpdated = review.lastUpdated ?? review.last_updated;
    return `<article class="product-review"><strong>${escapeHtml(memberUsername || "Member")}</strong> ${renderStars(review.rating)}
      <p>${escapeHtml(reviewText)}</p>
      <small class="review-updated">Last Updated: ${escapeHtml(formatDateTime(lastUpdated))}</small>
      <div class="review-comments">${comments || "<em>No comments yet.</em>"}</div>
      ${!isReviewAuthor ? `<button type="button" onclick="openCommentForm(${reviewId}, null, ${productId}, this)">Add comment</button>` : ""}
      <div class="comment-form-container"></div>
    </article>`;
  }).join("")}`;
}

// encodeURIComponent leaves ' unencoded, which would break the inline onclick string
function safeName(name) {
  return encodeURIComponent(name).replace(/'/g, "%27");
}

function renderStars(rating) {
  const n = Math.max(0, Math.min(5, Number(rating) || 0));
  return `<span class="stars" title="${n} out of 5">${"★".repeat(n)}</span>`;
}

function formatDateTime(value) {
  const d = value ? new Date(value) : null;
  return d && !Number.isNaN(d.getTime()) ? d.toLocaleString("en-US") : "-";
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
    const matchCategory = !category || productValue(p, "productType", "product_type") === category;
    return matchSearch && matchCategory;
  });

  if (sort === "price-asc") filtered.sort((a, b) => Number(productValue(a, "unitPrice", "unit_price")) - Number(productValue(b, "unitPrice", "unit_price")));
  else if (sort === "price-desc") filtered.sort((a, b) => Number(productValue(b, "unitPrice", "unit_price")) - Number(productValue(a, "unitPrice", "unit_price")));
  else if (sort === "name-asc") filtered.sort((a, b) => a.name.localeCompare(b.name));

  renderProducts(filtered);
}

function goToReview(productId, productName, mode = "create") {
  localStorage.setItem("selectedProductId", productId);
  localStorage.setItem("selectedProductName", decodeURIComponent(productName));
   // 'create' -> Create Review page; 'mine' -> all of this member's reviews
  window.location.href = mode === "mine" ? "/review/retrieve/all" : "/review/create";
}

function logout() {
  localStorage.clear();
  window.location.href = "/auth/login";
}

function showError(msg) {
  showMessage(msg, "error");
}

function showMessage(msg, type = "success") {
  const el = document.getElementById("message");
  el.textContent = msg;
  el.className = `message ${type}`;
}
