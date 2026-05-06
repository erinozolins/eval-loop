# eval-loop

> A weekly human-in-the-loop evaluation workflow for LLM classifiers — stratified sampling, prompt-version snapshotting, and a persistent verdict table. Operated from chat, not a notebook.

**Status: early.** Public sketch of a workflow I've been running internally for several months. The library is being extracted from production; the runbook is the part that matters today.

---

## What this is

Most teams shipping LLM classifiers in production end up doing one of three things:

1. **Trust the model.** No eval. Find out it regressed when a stakeholder complains.
2. **Build a Sheet.** Someone hand-codes 30 tickets a week into a spreadsheet. The Sheet drifts, the prompt changes underneath it, the verdicts become unmappable.
3. **Buy a platform.** A real eval platform with dashboards and SDK and seats. Useful, but most of the value is in the workflow, not the platform — and the workflow is small enough to own.

This repo is the third option, written down. It's the loop I run weekly against a Claude-based root-cause classifier in production: pull a stratified sample of recent classifications, review them in chat, persist verdicts to a typed table, and trend accuracy over time.

The two things I think it gets right that off-the-shelf tools usually don't:

- **Verdicts survive prompt changes.** The model's prediction, the prompt version (sha1 of the prompt file), and the model name are snapshotted at sample time. A verdict written today against `prompt_v3` stays valid and queryable after the daily classifier flips to `prompt_v4` tomorrow.
- **Sampling is stratified, not random.** Random samples waste reviewer time. The default mix biases toward low-confidence predictions and high-stakes categories, with a small random control so accuracy isn't gamed by stratification.

## Who it's for

You should consider this if you have:

- An LLM doing classification in production (root cause, intent, triage, routing, scoring)
- A stakeholder who needs to trust the output enough to act on it
- A reviewer (you, or a small team) willing to spend 30–60 min a week verifying samples

You should probably skip this if you have:

- A pure generative use case (open-ended writing, code, chat) — different eval shape, different tools
- A team large enough to staff a dedicated eval platform — go buy Braintrust or Humanloop
- An eval need that's better served by a fixed golden set rather than a rolling sample of production traffic

---

## Mental model

| Term | Meaning |
|---|---|
| **Eval run** | One sampling event. UUID-keyed. Lets you re-sample a week without overwriting prior verdicts. |
| **Stratum** | The reason a ticket was sampled (`low_confidence`, `coaching`, `family_<name>`, `random`). Persisted on the row so per-stratum accuracy is queryable. |
| **Verdict** | A reviewer's call on a single prediction. Has its own vocabulary per field (e.g., `correct` / `incorrect` / `partial` for category; `over` / `under` / `calibrated` for confidence). |
| **Prompt version** | `sha1[:12]` of the prompt file at sample time. Becomes the A/B key when prompts change. |
| **Reviewer** | Identified by email. Part of the merge key, so two reviewers can verdict the same ticket without overwriting each other. |

---

## Architecture

```
                 ┌─────────────────────────┐
                 │   Production LLM       │
                 │   classifier output    │
                 └────────────┬────────────┘
                              │
                              ▼
                  ┌──────────────────────┐
                  │  Stratified sampler  │
                  │  (low-conf / coach / │
                  │   family / random)   │
                  └──────────┬───────────┘
                             │
              ┌──────────────┼──────────────┐
              ▼              ▼              ▼
       ┌────────────┐  ┌──────────┐  ┌────────────┐
       │ Cursor     │  │   CLI    │  │  Notebook  │
       │ canvas     │  │          │  │  (any UI)  │
       │ + chat     │  │          │  │            │
       └─────┬──────┘  └────┬─────┘  └─────┬──────┘
             │              │              │
             └──────────────┴──────────────┘
                            │
                            ▼
                  ┌──────────────────────┐
                  │   Verdict storage    │
                  │   (Delta / DuckDB /  │
                  │    SQLite)           │
                  └──────────┬───────────┘
                             │
                             ▼
                  ┌──────────────────────┐
                  │  Trending queries    │
                  │  (accuracy / matrix /│
                  │   calibration / A/B) │
                  └──────────────────────┘
```

The canonical surface I use is Cursor + a Databricks MCP that drives sampling and verdict-recording from chat. The CLI is the fallback for people who don't live in Cursor; the notebook adapter is for people who already have one.

---

## Quickstart (demo)

> The demo runs against a public customer-support intent dataset, classified with a small local model, persisted to a SQLite file. No accounts, no API keys, no warehouse required. ~5 minutes.

```bash
git clone https://github.com/<your-username>/eval-loop.git
cd eval-loop
make demo            # bootstraps SQLite, classifies a sample, opens the review UI
```

Once the demo is running, walk through:

```bash
eval-loop sample --week 2026-05-04 --size 30
eval-loop review --week 2026-05-04                    # paginated CLI review
eval-loop record --week 2026-05-04 --from review.txt  # parses your verdicts
eval-loop trends                                       # weekly accuracy + confusion matrix
```

The Cursor surface is documented separately in [`docs/cursor-skill.md`](docs/cursor-skill.md) — same commands, just driven by trigger phrases in chat.

---

## Trigger phrases (Cursor surface)

Each phrase is a complete instruction. The skill does the rest.

| Trigger | What happens |
|---|---|
| `set up the eval table` | One-time. Runs the DDL against your storage backend. |
| `run weekly eval` | Pulls a stratified sample, opens a Canvas with one card per item, waits for verdicts in chat. |
| `record my verdicts: ...` | Parses your free-form verdicts, validates them, and merges into the eval table. |
| `show me eval trends` | Renders a Canvas: accuracy over time, confusion matrix, per-stratum accuracy, calibration. |
| `flag this for follow-up: ...` | Records a single-item verdict + follow-up flag without a full sampling round. |

---

## The eval table

The schema is opinionated — keep all fields, even when storage is cheap, because the value is in the joins.

| Field | Why it's here |
|---|---|
| `eval_week`, `eval_run_id` | Time bucket + sampling event. UUID per run lets you re-sample without duplicating. |
| `item_id`, `reviewer_email`, `reviewed_at` | Three of these form the merge key. Multiple reviewers per item is a feature, not a bug. |
| `predicted_*`, `prompt_version`, `model_name` | Snapshotted at sample time. Verdicts stay valid after the classifier re-runs. |
| `verdict_*`, `corrected_*` | The reviewer's call. Corrections feed the next golden-label dataset. |
| `verdict_summary_quality`, `verdict_confidence_calibration` | Eval is more than "is the label right" — capture summary quality and confidence calibration as first-class fields. |
| `flag_for_followup`, `verdict_notes` | The escape hatch. Every workflow needs one. |
| `sampling_stratum`, `sampled_at` | Per-stratum accuracy is the most useful operational query. |

Full DDL: [`storage/ddl/eval_reviews.sql`](storage/ddl/eval_reviews.sql).

---

## Sampling design

Default mix per weekly run, knob-driven:

| Stratum | Default share | Why |
|---|---|---|
| `low_confidence` | 33% | Self-flagged uncertainty. Highest signal per minute of review time. |
| `coaching` / high-stakes | 17% | Decisions that affect downstream actions (a person, a payment, a routing decision). Worth being sure. |
| `family_<name>` (balanced) | 33% | Forces coverage of minority categories. Without this, common categories dominate the sample. |
| `random` | 17% | Distribution-faithful baseline. Without it, accuracy can be inflated by stratification. |

The strata are filled in priority order; if a stratum is short on candidates, the family-balanced bucket absorbs the shortfall.

---

## Trending queries

Five queries cover ~90% of the questions you'll ask about your classifier:

- **Weekly accuracy** — overall and per-field correctness, by `eval_week`.
- **Confusion matrix** — predicted → corrected, only for verdicts that disagreed.
- **Per-stratum accuracy** — sanity check that strata are surfacing harder items.
- **Confidence calibration** — accuracy bucketed by predicted confidence (low / medium / high).
- **Prompt A/B comparison** — accuracy by `prompt_version` after a prompt change ships.

Each ships as plain SQL in [`storage/queries/`](storage/queries/) and as a method on the storage adapter.

---

## Adapters

Two axes of pluggability, three backends each:

| | DuckDB / SQLite | Databricks (Delta) | BYO (write your own) |
|---|---|---|---|
| **Storage** | Default for the demo. Single file. | The real-world target. CDC enabled on the eval table. | Implement `Storage` protocol. |

| | Anthropic / OpenAI | Local HF model | BYO classifier |
|---|---|---|---|
| **Classifier** | Default for "production-shaped" demos. | Default for the offline demo. | Implement `Classifier` protocol. |

The interfaces are deliberately small (a sampler, a storage layer, a classifier) so swapping backends doesn't fork the workflow.

---

## What this isn't

- **Not a generative-output evaluator.** No LLM-as-judge for free-form text (yet). The whole design assumes a discrete prediction space.
- **Not an observability platform.** No tracing, no spans, no prompt playground. Use Langfuse, Arize, or Phoenix alongside this.
- **Not a labeling tool.** It assumes you already have a classifier in production and want to verify its output. If you're labeling from scratch, look at Argilla or Label Studio.
- **Not a CI gate.** Designed for a weekly human review loop, not for blocking deploys. A CI gate version is on the roadmap but isn't the core use case.

---

## Roadmap

| Status | Item |
|---|---|
| Shipped (internal) | Cursor skill + Databricks-backed eval table, stratified sampling, verdict merge, trending queries |
| In progress (this repo) | Public extraction with DuckDB / SQLite default, CLI surface, demo dataset |
| Next | LLM-as-judge adapter for free-form summary-quality verdicts |
| Next | Multi-reviewer agreement metrics (Cohen's κ, Krippendorff's α) baked into trending |
| Later | CI gate mode (block PRs that drop accuracy on a frozen golden set) |
| Later | Web review UI for non-Cursor users |

---

## Related work

A non-exhaustive map of the space, with where this fits.

- **Inspect AI** (UK AISI) — strong on benchmark-style evaluation. Different shape: golden datasets, not rolling production samples.
- **Braintrust, Humanloop, Langfuse** — eval platforms. This repo is the workflow distilled out, for teams that want to own it instead of buy it.
- **RAGAS, DeepEval, TruLens** — model-graded eval libraries. Composable with this repo via the LLM-as-judge adapter (roadmap).
- **Argilla, Label Studio** — labeling tools. Earlier in the pipeline; complementary, not competing.

---

## License

MIT. See [LICENSE](LICENSE).

---

## About

I built the production version of this workflow at [Zapier](https://zapier.com) for a Claude-based DSAT root-cause classifier. The internal version stays internal; this repo is the design and the runbook, made portable. Notes, corrections, and PRs welcome.

— [Erin Ozolins](https://github.com/<your-username>)
