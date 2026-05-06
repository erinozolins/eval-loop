SELECT
  prompt_version,
  model_name,
  COUNT(*) AS reviewed,
  ROUND(
    100.0 * SUM(CASE WHEN verdict_label = 'correct' THEN 1 ELSE 0 END)
    / COUNT(*),
    1
  ) AS pct_correct
FROM eval_reviews
WHERE verdict_label IS NOT NULL
GROUP BY prompt_version, model_name
ORDER BY pct_correct DESC;
