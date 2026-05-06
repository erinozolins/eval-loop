SELECT
  predicted_label,
  corrected_label,
  COUNT(*) AS n
FROM eval_reviews
WHERE verdict_label IN ('incorrect', 'partial')
  AND corrected_label IS NOT NULL
GROUP BY predicted_label, corrected_label
ORDER BY n DESC;
