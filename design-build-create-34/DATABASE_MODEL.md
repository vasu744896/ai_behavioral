# Malafi Analytics — Database Model

All tables live in the Supabase Postgres `public` schema and are read-protected by
Row-Level Security (RLS). Only users with a matching row in `admin_profiles` where
`is_admin = true` can `SELECT` from analytic tables.

---

## 1. `admin_profiles`

Controls which authenticated users are treated as admins. Every signed-in user
is auto-upserted into this table by `AuthContext` on login.

| Column      | Type        | Notes                                    |
| ----------- | ----------- | ---------------------------------------- |
| user_id     | UUID (PK)   | References `auth.users.id`               |
| is_admin    | BOOLEAN     | Default `true`                           |
| created_at  | TIMESTAMPTZ | Default `now()`                          |

**RLS**: Authenticated users can read and insert **only their own row**
(`user_id = auth.uid()`).

---

## 2. `error_events` — powers **Error & Failures** screen

Raw event log of every error, API failure, and timeout observed across Malafi.

| Column            | Type        | Notes                                                    |
| ----------------- | ----------- | -------------------------------------------------------- |
| id                | UUID (PK)   | Default `gen_random_uuid()`                              |
| timestamp         | TIMESTAMPTZ | Event time, default `now()`                              |
| type              | TEXT        | e.g. `API Failure`, `Timeout`, `JS Error`, `Network`, `Auth`, `Validation` |
| message           | TEXT        | Human-readable error message                             |
| endpoint          | TEXT        | Affected API endpoint (nullable)                         |
| device            | TEXT        | `iOS`, `Android`, `Web`, `Tablet`, `Other`               |
| region            | TEXT        | KSA region — `Riyadh`, `Makkah`, `Eastern`, `Madinah`    |
| patients_affected | INTEGER     | Count of impacted patients                               |
| user_id           | UUID        | Acting user (nullable), references `auth.users.id`       |

**Indexes**: `timestamp`, `type`, `region`, `device`.

**RLS policy** `admins_read_error_events`: row visible only if caller has
`admin_profiles.is_admin = true`.

**Ingestion**: Edge function **`ingest-error-event`** (POST, CORS-enabled)
accepts `{ type, message, endpoint, device, region, patients_affected }` and
inserts via the service role key, bypassing RLS. Used by the *Simulate Error*
admin button.

**Seed**: ~600 rows spread over the last 7 days across all categories/regions.

**Consumed by**: `useErrorEvents()` → `ErrorFailuresPage.tsx`.

---

## 3. `user_journeys` — powers **User Paths** screen

Reconstructed end-to-end journeys users take through the app.

| Column               | Type          | Notes                               |
| -------------------- | ------------- | ----------------------------------- |
| id                   | BIGSERIAL PK  |                                     |
| path_steps           | TEXT[]        | Ordered list of screen/action names |
| users                | INTEGER       | Unique users who took this path     |
| share_pct            | NUMERIC(5,2)  | % of total users                    |
| avg_duration_seconds | INTEGER       | Average path duration               |
| conversion_rate      | NUMERIC(5,2)  | % who completed the path            |
| created_at           | TIMESTAMPTZ   | Default `now()`                     |

**Indexes**: `users DESC`, `conversion_rate DESC`.

**RLS policy** `admins_read_user_journeys`: admins only.

**Seed**: 8 representative journeys (Lab Results, Appointments, Telehealth, etc.).

**Consumed by**: `useUserJourneys()` → `UserPathPage.tsx`.

---

## 4. `funnel_steps` — powers **Drop-off Points** screen (funnel panel)

Ordered funnel stages for the primary conversion flow.

| Column      | Type          | Notes                           |
| ----------- | ------------- | ------------------------------- |
| id          | BIGSERIAL PK  |                                 |
| step_order  | INTEGER       | 1..N, controls display order    |
| step_name   | TEXT          | e.g. `App Launch`, `Login Success` |
| users       | INTEGER       | Users reaching this step        |
| dropoff_pct | NUMERIC(5,2)  | % lost from previous step       |
| created_at  | TIMESTAMPTZ   | Default `now()`                 |

**Index**: `step_order`.

**RLS policy** `admins_read_funnel_steps`: admins only.

**Seed**: 6 steps from App Launch → Action Completed.

---

## 5. `dropoff_screens` — powers **Drop-off Points** screen (top screens panel)

Top screens where users abandon the product.

| Column         | Type          | Notes                                         |
| -------------- | ------------- | --------------------------------------------- |
| id             | BIGSERIAL PK  |                                               |
| screen_name    | TEXT          | e.g. `Lab Results — PDF Download`             |
| users_affected | INTEGER       | Users that bounced here                       |
| dropoff_pct    | NUMERIC(5,2)  | % of entries that drop                        |
| reason         | TEXT          | Diagnosed root cause (nullable)               |
| severity       | TEXT          | CHECK (`high` \| `medium` \| `low`)           |
| created_at     | TIMESTAMPTZ   | Default `now()`                               |

**Index**: `dropoff_pct DESC`.

**RLS policy** `admins_read_dropoff_screens`: admins only.

**Seed**: 6 critical screens with severity bands.

**Consumed by**: `useDropoffData()` → `DropoffPage.tsx`.

---

## 6. `feature_usage` — powers **Feature Usage** screen

Per-action adoption, volume, and 30-day trend across every tracked feature
group in Malafi.

| Column             | Type         | Notes                                                 |
| ------------------ | ------------ | ----------------------------------------------------- |
| id                 | BIGSERIAL PK |                                                       |
| group_name         | TEXT         | e.g. `Health Records`, `Appointments`                 |
| group_icon         | TEXT         | lucide-react icon name (e.g. `FileText`, `Calendar`)  |
| group_color        | TEXT         | Tailwind accent — `emerald`, `blue`, `rose`, `orange`, `indigo`, `teal`, `lime`, `amber` |
| action_name        | TEXT         | Instrumented event key (e.g. `lab_result_viewed`)     |
| users              | INTEGER      | Unique users performing the action (30d)              |
| percent            | NUMERIC(5,2) | % of total active users who performed it              |
| actions_count      | INTEGER      | Raw action count (30d)                                |
| trend_pct          | NUMERIC(5,2) | Delta vs. prior 30-day window (can be negative)       |
| is_positive_metric | BOOLEAN      | `true` for healthy actions, `false` for failure metrics (e.g. `login_failure`, `payment_failed`) — drives bar color |
| sort_order         | INTEGER      | Controls visual ordering in the table                 |
| created_at         | TIMESTAMPTZ  | Default `now()`                                       |

**Indexes**: `sort_order`, `group_name`.

**RLS policy** `admins_read_feature_usage`: admins only.

**Seed**: 23 rows across 9 feature groups — Login/Authentication, Health
Records, Appointments, Previsit Actions, Postvisit Actions, Telehealth,
Communication, Prescription Management, Billing & Payments.

**Consumed by**: `useFeatureUsage()` → `FeatureTable.tsx`.

---

## Access pattern (summary)

```
auth.users
   │
   ▼
admin_profiles (is_admin = true)
   │  grants SELECT on →
   ├── error_events       → useErrorEvents()   → ErrorFailuresPage
   │       ▲ ingest-error-event (service role, CORS POST)
   ├── user_journeys      → useUserJourneys()  → UserPathPage
   ├── funnel_steps       ─┐
   ├── dropoff_screens    ─┴─ useDropoffData() → DropoffPage
   └── feature_usage      → useFeatureUsage()  → FeatureTable
```

Every analytic screen is **database-driven** — there are no hardcoded arrays
left in the React components. All writes to `error_events` flow through the
`ingest-error-event` edge function using the service role key.
