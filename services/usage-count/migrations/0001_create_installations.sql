CREATE TABLE IF NOT EXISTS installations (
  installation_id TEXT PRIMARY KEY NOT NULL CHECK(length(installation_id) = 36),
  last_seen_day TEXT NOT NULL CHECK(length(last_seen_day) = 10)
) WITHOUT ROWID;
