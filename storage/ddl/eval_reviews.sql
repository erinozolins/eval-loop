-- eval_reviews table
-- One row per (eval_run_id x item_id x reviewer_email) verdict.

CREATE TABLE IF NOT EXISTS eval_reviews (
  eval_week DATE,
  eval_run_id TEXT,
  item_id TEXT,
  reviewer_email TEXT,
  reviewed_at TIMESTAMP,
  predicted_label TEXT,
  predicted_confidence DOUBLE,
  predicted_summary TEXT,
  prompt_version TEXT,
  model_name TEXT,
  verdict_label TEXT,
  corrected_label TEXT,
  verdict_summary_quality TEXT,
  verdict_confidence_calibration TEXT,
  verdict_notes TEXT,
  flag_for_followup BOOLEAN,
  sampling_stratum TEXT,
  sampled_at TIMESTAMP,
  loaded_at TIMESTAMP
);
