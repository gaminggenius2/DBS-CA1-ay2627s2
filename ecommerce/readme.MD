# HydroMax Shop – ST0525 DBS CA1

An online shopping web app (Node.js + Express + PostgreSQL) extended with:

1. **Review management** – members create, update, delete and list their own reviews
2. **Comment management** – members comment on reviews and reply to comments (nested replies)
3. **Admin dashboard** – filter, sort and summarise sales orders, with CSV export

All validation, access control and data retrieval for these features lives in the database as
stored procedures / functions. The Node.js code only passes values in and shows the result or the
error message.

## Prerequisites

- Node.js 18 or newer, and npm
- PostgreSQL 14 or newer (developed on 16) and pgAdmin

## Setup

### 1. Create the database

In pgAdmin, create an empty database called `ecommerce` (or any name – it must match `DB_NAME` in `.env`).

### 2. Run the SQL files, in this order

Open each file in pgAdmin's Query Tool on the `ecommerce` database and run it (F5):

| Order | File | What it does |
|---|---|---|
| 1 | `CreateDbTable.sql` | The 5 starter tables (drops and recreates them – only run once) |
| 2 | `SeedData.sql` | Starter data: members, products, orders |
| 3 | `review_tables.sql` | New tables `review` and `comment` |
| 4 | `review_functions.sql` | `create_review`, `update_review`, `delete_review`, `get_reviews` |
| 5 | `comment_management.sql` | `create_comment`, `get_comments`, `delete_comment` |
| 6 | `admin_dashboard.sql` | `get_sale_order_summary`, `get_sales_analytics` |

`review_tables.sql` drops and recreates `review` and `comment`, so re-running it deletes all reviews and comments.

### 3. Configure the app

Copy `.env.example` to `.env` and fill in your PostgreSQL details:

```
PORT=3000
DB_HOST=localhost
DB_PORT=5432
DB_USER=postgres
DB_PASSWORD=your_password_here
DB_NAME=ecommerce
JWT_SECRET=any_long_random_text
JWT_EXPIRES_IN=1h
```

### 4. Install and run

```
npm install
npm start          # or: npm run dev   (auto-restarts with nodemon)
```

Open http://localhost:3000

### 5. Log in

| Role | Username | Password |
|---|---|---|
| Admin | `admin` | `Password1!` |
| Member | `johnsmith` | `Password1!` |

If login fails with "Invalid username or password", the password hashes in `SeedData.sql` do not match
`Password1!` on your machine. Run `node generateHash.js`, then in pgAdmin run
`UPDATE public.member SET password = '<the hash it printed>';`

## Pages

| URL | Who | What |
|---|---|---|
| `/product/retrieve` | member | Products, each with its reviews and nested comments (add comment, reply, delete own comment) |
| `/review/create` | member | Create a review (opened from a product's "Write a Review" button) |
| `/review/retrieve/all` | member | All of the member's reviews, with Update / Delete buttons |
| `/review/update?id=…` | member | Update a review |
| `/review/delete?id=…` | member | Delete a review (and its comments) |
| `/admin/dashboard/salesOrderSummary` | admin | Sales order summary, grouped reports, CSV export |

## Database objects

| Name | Type | Purpose |
|---|---|---|
| `review` | table | One review per member per product; rating 1–5; `last_updated` |
| `comment` | table | Comment on a review; `parent_comment_id` makes replies nest |
| `create_review(member, product, rating, text)` | procedure | Only for a product in one of the member's COMPLETED orders; one review per product |
| `update_review(review, member, rating, text)` | procedure | Owner only |
| `delete_review(review, member)` | procedure | Owner only; comments are removed by `ON DELETE CASCADE` |
| `get_reviews(member)` | function | The member's reviews with product names, newest first |
| `create_comment(review, member, text, parent)` | procedure | The review author cannot post a top-level comment on their own review; they may reply to other members' comments |
| `get_comments(review)` | function | Recursive query; returns `depth` and a sort path so replies follow their parent |
| `delete_comment(comment, member)` | procedure | Owner only; its replies are removed with it |
| `get_sale_order_summary(...)` | function | Joins member, order, item and product; filters, sorts, and returns KPI totals |
| `get_sales_analytics(...)` | function | Grouped report (by product, member or age group) with filters and sorting |

## Assumptions

- A member may review a product once (unique on member + product). To change it, they update it.
- Only COMPLETED orders count as "ordered" for reviewing.
- Deleting a comment deletes its replies; deleting a review deletes all its comments.
- Review rating is a whole number from 1 to 5; review and comment text cannot be blank.
- Dashboard totals cover every order status unless a status filter is chosen.

## Testing the stored procedures in pgAdmin

Run these against a freshly seeded database (ids depend on the sequences, so adjust them if you have already created reviews or comments).

Find valid member and product ids:

```sql
SELECT so.id AS order_id, so.member_id, m.username, so.status, soi.product_id, p.name
FROM public.sale_order so
JOIN public.member m ON so.member_id = m.id
JOIN public.sale_order_item soi ON so.id = soi.sale_order_id
JOIN public.product p ON soi.product_id = p.id
ORDER BY so.id;
```

Reviews:

```sql
-- 1. Should FAIL (member 1 is an admin with no completed order for product 2)
CALL public.create_review(1, 2, 5, 'Should fail');
-- 2. Should SUCCEED (member 2 has a COMPLETED order containing product 1)
CALL public.create_review(2, 1, 5, 'Great bottle!');
-- 3. Retrieve member 2's reviews
SELECT * FROM public.get_reviews(2);
-- 4. Should FAIL (member 3 does not own review 1)
CALL public.update_review(1, 3, 2, 'Hacked update');
-- 5. Should SUCCEED (the owner)
CALL public.update_review(1, 2, 4, 'Updated text');
```

Comments:

```sql
-- 1. Should FAIL (review author, top-level comment on own review)
CALL public.create_comment(1, 2, 'Commenting on my own review', NULL);
-- 2. Should SUCCEED (another member, top-level comment)
CALL public.create_comment(1, 3, 'Nice review!', NULL);
-- 3. Should SUCCEED (review author replies to comment 1)
CALL public.create_comment(1, 2, 'Thanks for replying!', 1);
-- 4. Nested view
SELECT * FROM public.get_comments(1);
-- 5. Deleting a review removes its comments
CALL public.delete_review(1, 2);
SELECT * FROM public.get_comments(1);   -- now empty
```

Dashboard (`/admin/dashboard/salesOrderSummary`): 
 set the date range to `01/01/2025` – `05/05/2025` to see data.

## Project structure

```
app.js                      Express app: API routes + page routes
config/database.js          pg pool, query logging, snake_case -> camelCase
middleware/auth.js          verifyToken (JWT), verifyAdmin
routes/ controllers/ models/   one set each for auth, products, reviews, comments, admin
utils/dbError.js            turns database errors into HTTP responses
public/                     front-end pages (auth, product, review, admin/dashboard)
*.sql                       schema, functions and procedures (run order above)
```Test for functions:

find valid ids
SELECT so.id AS order_id, so.member_id, m.username, so.status, soi.product_id, p.name
FROM public.sale_order so
JOIN public.member m ON so.member_id = m.id
JOIN public.sale_order_item soi ON so.id = soi.sale_order_id
JOIN public.product p ON soi.product_id = p.id
ORDER BY so.id;
this will return  order_id, so.member_id, m.username, so.status, soi.product_id, p.name

create_review, get_reviews, update_review:
-- 1. Should FAIL ( order isn't COMPLETED)
CALL public.create_review(1, 2, 5, 'Should fail');

-- 2. Should SUCCEED (use a valid member_id + product_id from a COMPLETED order above)
CALL public.create_review(2, 1, 5, 'Great bottle!');

-- 3. Retrieve reviews for member 2
SELECT * FROM public.get_reviews(2);

-- 4. Should FAIL (wrong member trying to update review ID 1)
CALL public.update_review(1, 3, 2, 'Hacked update');

-- 5. Should SUCCEED (owner updating review ID 1)
CALL public.update_review(1, 2, 4, 'Updated text');

Test create_comment, get_comments, delete_comment, delete_review:

-- 1. Should FAIL (review author posting top-level comment on own review)
CALL public.create_comment(1, 2, 'Commenting on my own review', NULL);

-- 2. Should SUCCEED (another member posting top-level comment)
CALL public.create_comment(1, 3, 'Nice review!', NULL);

-- 3. Should SUCCEED (review author replying to comment ID 1)
CALL public.create_comment(1, 2, 'Thanks for replying!', 1);

-- 4. View nested tree output
SELECT * FROM public.get_comments(1);

-- 5. Test deleting a review cascades to comments
CALL public.delete_review(1, 2);
SELECT * FROM public.get_comments(1); -- Should now be empty

ADMIN table
set date to 01/01/2025 to 05/02/2025