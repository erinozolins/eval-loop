SELECT
  CASE
    WHEN predicted_confidence < 0.7 THEN 'low (<0.7)'
    WHEN predicted_confidence < 0.9 THEN 'medium (0.7-0.9)'
    ELSE 'high (>=0.9)'
  END AS confidence_bucket,
  COUNT(*) AS reviewed,
  ROUND(
    100.0 * SUM(CASE WHEN verdict_label = 'correct' THEN 1 ELSE 0 END)
    / COUNT(*),
    1
  ) AS pct_correct
FROM eval_reviews
WHERE verdict_label IS NOT NULL
GROUP BY 1
ORDER BY 1;
