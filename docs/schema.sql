BEGIN;

-- 1. YOUR account
CREATE TABLE x_accounts (
  id           BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  x_user_id    TEXT NOT NULL UNIQUE CHECK (x_user_id ~ '^[0-9]+$'),
  username     TEXT NOT NULL,
  display_name TEXT,
  created_at   TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at   TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 2. Everyone who follows you or whom you follow
CREATE TABLE x_users (
  id                BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  x_user_id         TEXT NOT NULL UNIQUE CHECK (x_user_id ~ '^[0-9]+$'),
  username          TEXT,
  display_name      TEXT,
  profile_image_url TEXT,
  created_at        TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at        TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 3. One row per import / sync
CREATE TABLE snapshots (
  id                 BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  x_account_id       BIGINT NOT NULL REFERENCES x_accounts(id) ON DELETE CASCADE,
  source             TEXT NOT NULL CHECK (source IN ('ARCHIVE', 'API')),
  status             TEXT NOT NULL DEFAULT 'PROCESSING'
                     CHECK (status IN ('PROCESSING', 'COMPLETED', 'FAILED')),
  follower_count     INTEGER NOT NULL DEFAULT 0 CHECK (follower_count >= 0),
  following_count    INTEGER NOT NULL DEFAULT 0 CHECK (following_count >= 0),
  followers_complete BOOLEAN NOT NULL DEFAULT FALSE,
  following_complete BOOLEAN NOT NULL DEFAULT FALSE,
  completed_at       TIMESTAMPTZ,
  created_at         TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CHECK (status <> 'COMPLETED' OR completed_at IS NOT NULL)
);
CREATE INDEX idx_snapshots_account_created
  ON snapshots (x_account_id, created_at DESC);

-- 4. Who was in each snapshot, and in which direction
CREATE TABLE snapshot_relationships (
  snapshot_id       BIGINT NOT NULL REFERENCES snapshots(id) ON DELETE CASCADE,
  x_user_id         TEXT   NOT NULL REFERENCES x_users(x_user_id),
  relationship_type TEXT   NOT NULL CHECK (relationship_type IN ('FOLLOWER', 'FOLLOWING')),
  PRIMARY KEY (snapshot_id, x_user_id, relationship_type)
);
CREATE INDEX idx_snaprel_snapshot_type_user
  ON snapshot_relationships (snapshot_id, relationship_type, x_user_id);
CREATE INDEX idx_snaprel_user
  ON snapshot_relationships (x_user_id);

-- 5. Detected changes between two snapshots
CREATE TABLE follower_events (
  id                   BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  x_account_id         BIGINT NOT NULL REFERENCES x_accounts(id) ON DELETE CASCADE,
  x_user_id            TEXT   NOT NULL REFERENCES x_users(x_user_id),
  event_type           TEXT   NOT NULL CHECK (event_type IN ('FOLLOWED', 'UNFOLLOWED')),
  status               TEXT   NOT NULL DEFAULT 'PENDING'
                       CHECK (status IN ('PENDING', 'CONFIRMED')),
  previous_snapshot_id BIGINT REFERENCES snapshots(id) ON DELETE SET NULL,
  current_snapshot_id  BIGINT NOT NULL REFERENCES snapshots(id) ON DELETE CASCADE,
  detected_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  confirmed_at         TIMESTAMPTZ,
  UNIQUE (current_snapshot_id, x_user_id, event_type),
  CHECK ((status = 'CONFIRMED') = (confirmed_at IS NOT NULL))
);
CREATE INDEX idx_events_account_type_status
  ON follower_events (x_account_id, event_type, status);
CREATE INDEX idx_events_user
  ON follower_events (x_user_id);

-- 6. Import attempts
CREATE TABLE imports (
  id            BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  x_account_id  BIGINT NOT NULL REFERENCES x_accounts(id) ON DELETE CASCADE,
  snapshot_id   BIGINT REFERENCES snapshots(id) ON DELETE SET NULL,
  source        TEXT NOT NULL CHECK (source IN ('ARCHIVE', 'API')),
  status        TEXT NOT NULL DEFAULT 'PROCESSING'
                CHECK (status IN ('PROCESSING', 'COMPLETED', 'FAILED')),
  file_name     TEXT,
  error_message TEXT,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  completed_at  TIMESTAMPTZ
);
CREATE INDEX idx_imports_account_created
  ON imports (x_account_id, created_at DESC);

-- 7. Groups of accounts picked for review
CREATE TABLE review_lists (
  id           BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  x_account_id BIGINT NOT NULL REFERENCES x_accounts(id) ON DELETE CASCADE,
  name         TEXT NOT NULL,
  status       TEXT NOT NULL DEFAULT 'OPEN' CHECK (status IN ('OPEN', 'COMPLETED')),
  created_at   TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at   TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX idx_review_lists_account
  ON review_lists (x_account_id, created_at DESC);

-- 8. The accounts inside each list, plus your decision on each
CREATE TABLE review_list_items (
  id             BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  review_list_id BIGINT NOT NULL REFERENCES review_lists(id) ON DELETE CASCADE,
  x_user_id      TEXT   NOT NULL REFERENCES x_users(x_user_id),
  review_status  TEXT   NOT NULL DEFAULT 'PENDING'
                 CHECK (review_status IN ('PENDING', 'OPENED', 'UNFOLLOWED', 'KEPT', 'SKIPPED')),
  created_at     TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  reviewed_at    TIMESTAMPTZ,
  UNIQUE (review_list_id, x_user_id)
);
CREATE INDEX idx_review_items_user
  ON review_list_items (x_user_id);

COMMIT;