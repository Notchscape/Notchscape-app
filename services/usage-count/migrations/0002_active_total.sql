CREATE VIEW active_installations_30d AS
SELECT COUNT(*) AS active_installations_30d
FROM installations WHERE last_seen_day >= date('now', '-29 days');
