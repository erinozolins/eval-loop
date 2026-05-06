SELECT
  sampling_stratum,
  COUNT(*) AS reviewed,
  ROUND(
    100.0 * SUM(CASE WHEN verdict_label = 'correct' THEN 1 ELSE 0 END)
    / COUNT(*),
    1
  ) AS pct_correct
FROM eval_reviews
WHERE verdict_label IS NOT NULL
GROUP BY sampling_stratum
ORDER BY pct_correct ASC;
