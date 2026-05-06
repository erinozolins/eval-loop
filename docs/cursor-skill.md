# Cursor skill interface

This document describes the Cursor surface for the weekly eval workflow.
It mirrors the CLI commands in the README, but is driven by natural language
trigger phrases in chat.

## Trigger phrases

| Trigger | Action |
|---|---|
| `set up the eval table` | Runs the DDL in `storage/ddl/eval_reviews.sql`. |
| `run weekly eval` | Pulls a stratified sample and opens a Canvas with one card per item. |
| `record my verdicts: ...` | Parses verdicts from chat and merges them into `eval_reviews`. |
| `show me eval trends` | Renders a Canvas with accuracy, confusion matrix, and calibration. |
| `flag this for follow-up: ...` | Records one item verdict and follow-up flag. |

## Optional knobs

You can add overrides inline:

- `run weekly eval, sample 50, lookback 14 days`
- `run weekly eval, low confidence 40%, random 10%`

## Verdict format

Free-form text is fine. The parser looks for item ids and maps your language
to the verdict fields.

Examples:

- `items 123 124 125 all correct`
- `123 - wrong, should be "Billing - Refund"`
- `124 - partial, family is right but label should be "Workflow Friction"`
- `125 - confidence over, summary quality poor`
- `flag 124 for follow-up`

## Fields expected per item

At minimum the sampler should return:

- `item_id`
- `predicted_label`
- `predicted_confidence`
- `predicted_summary`
- `sampling_stratum`
