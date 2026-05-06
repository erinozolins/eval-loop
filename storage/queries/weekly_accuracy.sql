SELECT
  eval_week,
  COUNT(*) AS reviewed,
  ROUND(
    100.0 * SUM(CASE WHEN verdict_label = 'correct' THEN 1 ELSE 0 END)
    / COUNT(*),
    1
  ) AS pct_correct,
  COUNT(DISTINCT reviewer_email) AS reviewers
FROM eval_reviews
WHERE verdict_label IS NOT NULL
GROUP BY eval_week
ORDER BY eval_week DESC;
