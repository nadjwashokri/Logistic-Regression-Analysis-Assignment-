# CLAUDE.md — Logistic Regression Assignment

Guidance for Claude (and any collaborator) working in this R project.

## What this project is
DrPH Sem 1, Multivariable Analysis (Prof Kim). The **logistic regression part**
of the assignment brief (`Assignment Prof Kim Stats.docx`): simulate a
dataset, then analyse whether depression is associated with years working,
physical activity and obesity, including a `phys_activity × obesity`
interaction. The linear (QOL) part of the brief is **out of scope** here.

## Workflow: RREAAAPP, done one step at a time
| Step | RREAAAPP stage(s) | Main output |
|---|---|---|
| 0. Generate data | — | `scripts/01_generate_data.R`, `data/raw/depression_data.csv` |
| 1. Reason | Reason | Research question, objectives, hypotheses |
| 2. Analyse | Read, Explore, Assume, Apply, Assess | `scripts/02_…` onward |
| 3. Result | Explore, Assume, Apply, Assess | Tables/figures in `output/` |
| 4. Interpretation | Present | Quarto report incl. sensitivity fit |
| 5. Publish | Publish | GitHub repo + Posit Connect |

Rules:
- **One step per request.** Finish a step, report, and wait for the user before
  starting the next. Ask questions when the task is ambiguous.
- In **Explore**, flag anything suspicious; do **not** act on it (no deleting,
  recoding or transforming) until the Assess step.
- Never edit `data/raw/`. Derived data go to `data/processed/`.
- The raw data are regenerated only by `scripts/01_generate_data.R`
  (`set.seed(2026)`, n = 400).

## Coding conventions
- R ≥ 4.6, tidyverse style, `|>` pipe, snake_case, 2-space indent.
- Run scripts from the project root (the `.Rproj` folder); use relative paths.
- Number scripts in run order: `01_generate_data.R`, `02_read_clean.R`, …
- Comment *why*, not only *what*. Each script starts with a header block
  (purpose, inputs, outputs).
- Variable coding:
  - `depression`: 0 = not depressed, **1 = depressed** (event modelled)
  - `obesity`: **0 = not obese (reference)**, 1 = obese
- Report odds ratios with 95% CIs; keep p-values to 3 d.p. (`<0.001`).

## Layout
```
scripts/            numbered R scripts
data/raw/           simulated data (read-only after generation)
data/processed/     cleaned data
output/figures/     PNG figures
output/tables/      CSV/HTML tables
report/             Quarto document (.qmd)
IMPLEMENTATION.md   step-by-step plan and progress log
README.md           project overview + data-generation documentation
```

## Simulation truth (for checking later steps)
True coefficients are documented in `README.md` ("Data generation"). Five rows
(ids 396–400) are planted, in-range unusual cases meant to show up in the
Assess step. In the analysis, find them with the usual diagnostics, as any
analyst would, then compare against this list.
