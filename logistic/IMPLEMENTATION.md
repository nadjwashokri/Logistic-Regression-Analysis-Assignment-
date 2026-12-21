# IMPLEMENTATION.md — Plan and progress log

Logistic regression assignment, following **RREAAAPP**
(Reason · Read · Explore · Assume · Apply · Assess · Present · Publish),
grouped into five working steps plus data generation. Each step is done on its
own and reviewed before moving on.

Status key: ☐ not started · ◐ in progress · ☑ done

---

## Step 0 — Generate dataset ☑
- [x] `scripts/01_generate_data.R` — n = 400, `set.seed(2026)`
- [x] `data/raw/depression_data.csv`
- [x] README "Data generation" section: true coefficients, rationale, expected ORs
- [x] Checks: ranges, % obese, % depressed, no out-of-range values
- Design decisions (agreed with user):
  - Logistic part of the brief only
  - `phys_activity × obesity` interaction: first β₄ = 0.20 (only ~22% power,
    not detected); regenerated with β₄ = 0.45 and wider activity spread (~90% power)
  - Mild correlation: obese participants have lower activity on average
  - Five planted in-range unusual cases (ids 396–400) for the Assess step

## Step 1 — Reason ☑
- [x] Research question (population: working adults, general)
- [x] Objectives (1 general + 5 specific)
- [x] Hypotheses H1–H4 as H0/H1 per term, with expected direction
- [x] Dataset structure table (variables, roles, types, coding; EPV ≈ 30)
- Written in `report/logistic_regression.qmd` (Introduction); renders to HTML.
  Group member names still to be added.

## Step 2 — Analyse (Read, Explore, Assume, Apply, Assess) ☑
Decisions agreed: common influence cut-offs (|std resid| > 2, leverage > 2p/n,
Cook's D > 4/n, |DFBETAS| > 2/√n); Box–Tidwell + empirical-logit plots for
linearity; scripts now, report write-up in Step 3.
- [x] `00_setup.R`: shared packages, colours (validated blue/orange), theme, helpers
- [x] **Read** `02_read_clean.R`: typed import, `clean_names()`, label check,
      factor coding (`depression` event = depressed; `obesity` ref = not obese)
- [x] **Explore** `03_explore.R`: summaries overall/by group, frequencies,
      crosstab, bivariate tests, Pearson/Spearman correlations, 6 figures.
      15 rows flagged (no action): ids 396–400 (edge values; 396/397
      depressed in the lowest-risk corner, 398/400 not depressed in the
      highest-risk corner), 8 edge values, and two identical-record pairs
      (15 & 369, 243 & 314; chance, from 1-decimal rounding). No Tukey outliers, no missing values
- [x] **Assume** (in `04_models.R`): assumptions table (Bernoulli outcome,
      independence, linear logit, no multicollinearity, no undue influence,
      correct specification, EPV); EPV = 41 (M1), 31 (M2)
- [x] **Apply** `04_models.R`: 3 simple models, Model 1, Model 2, LR test,
      fit stats (AIC, BIC, McFadden/Cox–Snell/Nagelkerke/Tjur R², AUC),
      conditional effects from Model 2
- [x] **Assess** `05_diagnostics.R`: Box–Tidwell, empirical logit, runs test,
      VIF (raw + centred), Hosmer–Lemeshow, calibration, binned residuals,
      omitted-term LR tests, residuals/leverage/Cook's/DFBETAS + 4 figures
- Key findings to carry into Step 3 (regenerated data, β₄ = 0.45):
  - Crude ORs: activity 0.76/pt (p<0.001), obesity 2.92 (p<0.001),
    years 1.02 (p = 0.10)
  - Model 1: activity 0.79, obesity 2.27, years 1.02 (n.s.)
  - Model 2: interaction β₄ = 0.344, OR 1.41 (p = 0.005); LR test vs Model 1
    χ² = 8.05, p = 0.005; AIC 458 → 452. Activity OR 0.70 (non-obese) vs
    0.98 (obese). Obese vs not: OR 1.15 at PA 2.5, 2.90 at 5.2, 6.39 at 7.5
  - Years working not significant in any model (true OR 1.03 is small)
  - Assumptions: Box–Tidwell p = 0.14, 0.55; HL p = 0.95 (Model 2) vs 0.16
    (Model 1); no omitted term significant (years² p = 0.075, borderline);
    VIF ≈ 6 in raw Model 2, < 2 after centring
  - Runs test p = 0.007: in logistic regression it is a runs test on the
    outcome order; id order is arbitrary, so treat as a chance finding (~1%
    of random orders give p < 0.01). Independence rests on the design
  - Influence: 396 & 397 have the largest Cook's D (std resid ≈ 5); 399, 398
    and 400 have the highest leverage. Also flagged: 55, 256, 10 (depressed
    despite high activity, not obese). 13 obs meet ≥ 3 criteria

## Step 3 — Result (Explore, Assume, Apply, Assess) ☑
Decisions agreed: the report re-runs scripts 02–05 at render time (one source
of truth; 01 not re-run); gt + gtsummary tables; full interpretation written
in this step (not deferred to Step 4).
- [x] Part A: generation summary, true-parameter table, power rationale,
      planted cases, checks (inline), folded script listing
- [x] Part B: Table 1 by depression and by obesity (gtsummary), 6 figures,
      correlation table, quintile effect-modification preview, flag table
- [x] Part C: assumptions table + EPV, crude ORs, Model 1/2 side-by-side
      (β, SE, OR 95% CI, p), fit table (AIC, BIC, 4 pseudo-R², AUC, LR test),
      conditional effects; interpretation against H1–H4
- [x] Part D: Box–Tidwell, linearity plot, independence + runs-test caveat,
      VIF (raw/centred), HL, calibration, binned residuals, omitted terms,
      influence counts/table/plots, check against planted cases, remedial
      measures, summary table
- All numbers in the text are inline R, so they update if the data change.
- Notes for Step 4: planted cases push the interaction in opposite directions
  (396/397/399 down, 398/400 up), so the sensitivity fit should report both
  "drop all 13 (≥ 3 criteria)" and "drop planted 5"; also years² refit.

## Step 4 — Interpretation (Present) ☑
Decisions agreed: APA 7 (hand-written; no CSL download), 4 members added,
extras = forest plot, predicted-risk table, abstract, truth-vs-estimate table.
- [x] `06_present.R`: interaction plot (Model 2, and Model 1 vs 2), forest
      plot, predicted risks + simulated risk differences, truth vs estimate,
      sensitivity S1 (drop 13 obs ≥ 3 criteria), S2 (drop planted 396–400),
      S3 (+ years²), leave-one-out
- [x] Part E: interaction, forest, practical significance, model comparison,
      sensitivity, truth recovery, assumptions summary, influence impact,
      limitations, suggestions, conclusion
- [x] Abstract, group members (YAML + table), in-text citations, references
- Key results: non-obese activity 2→8 lowers P(depression) 49% → 10%
  (−39 points); obese ~flat (−3 points, CI −29 to +24). Interaction
  significant in all fits; LOO β4 0.321–0.374. S1 overshoots truth; S2 moves
  towards truth. Years working fragile (p 0.16 main, ~0.02 without
  influential cases). All 5 true β inside 95% CIs.

## Step 5 — Publish ☑
- [x] Public GitHub repo: https://github.com/nadjwashokri/Logistic-Regression-Analysis-Assignment-
      (the group created it under this name; the brief suggests `regression-analysis-assignment`)
  - `main`: this project in `logistic/` (brief .docx excluded), `linear/` placeholder, top README
  - `publish`: only `index.html` (the rendered report), used by Posit
- [x] Report on Posit Connect Cloud: https://01a29703-dac7-c9e4-c1d2-7ba74a29e387.share.connect.posit.cloud (Static Document, branch `publish`)
- [x] GitHub link added to the report (under Group members)
- Why static: `quarto publish` could not sign in (network resets login.posit.cloud);
  publishing from `main` failed because Connect Cloud sees R files anywhere in the
  repo and demands a manifest.json (and lists R only up to 4.6.0; we use 4.6.1).
- Update loop: render report → `bash tools/sync_to_repo.sh` → push `main publish`
  from the repo folder → Republish on Connect Cloud.

---

## Log
- 2026-12-21 — Project created; Step 0 (data generation) completed.
- 2026-12-21 — Step 1 (Reason) completed; Quarto report started.
- 2026-12-21 — Step 2 (Analyse) completed: scripts 00, 02–05; interaction not detected (low power).
- 2026-12-21 — Data regenerated (β₄ 0.20 → 0.45, wider activity spread; ~90% power); scripts 02–05 rerun; interaction now detected (p = 0.005).
- 2026-12-21 — Step 3 (Result) completed: report Parts A–D written and rendered.
- 2026-12-21 — Step 4 (Interpretation) completed: 06_present.R, Part E, abstract, references, members.
- 2026-12-21 — Step 5 (Publish) completed: GitHub repo (main + publish branches), Posit Connect Cloud static report.
- 2026-12-21 — Rubric review fixes: labelled all code chunks, clarified risk-difference wording, verified references (DOIs added), added renv.lock, repo made logistic-only (linear/ removed).
