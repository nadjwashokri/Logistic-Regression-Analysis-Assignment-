# Logistic Regression Assignment — Depression, Work Tenure, Physical Activity and Obesity

**Group:** Dr. Mohd Sharif bin Mohd Ali (24203196) · Dr. Nurul Nadjwa binti Mohamed Shokri (24203297) ·
Dr. Lailatul Nur binti Noor Azmi (24203200) · Dr. Nur Ainatun Nadrah binti Mizam (24203207)

**Key finding:** physical activity is associated with lower odds of depression in
non-obese adults (OR 0.70 per point) but not in obese adults (OR 0.98);
interaction OR 1.41, p = 0.005, robust in all sensitivity analyses.

DrPH Semester 1 · Multivariable Analysis (Prof Kim).
Logistic regression part of the assignment, done with the **RREAAAPP** workflow
(Reason · Read · Explore · Assume · Apply · Assess · Present · Publish).
See `IMPLEMENTATION.md` for the step-by-step plan and progress.

## Project structure
```
logistic-regression-assignment.Rproj
scripts/00_setup.R             shared packages, theme, colours, helpers
scripts/01_generate_data.R     simulate the dataset
scripts/02_read_clean.R        Read: import, clean names, coding
scripts/03_explore.R           Explore: summaries, plots, flags
scripts/04_models.R            Assume + Apply: simple, Model 1, Model 2
scripts/05_diagnostics.R       Assess: assumptions, fit, influence
scripts/06_present.R           Present: interaction plot, forest plot, predicted risks, sensitivity
data/raw/depression_data.csv   simulated raw data (n = 400)
data/processed/                cleaned data
output/figures, output/tables  results (PNG, CSV)
output/models/                 fitted model objects (.rds)
report/logistic_regression.qmd Quarto report (renders to HTML)
renv.lock                      exact R and package versions used
tools/sync_to_repo.sh          copy this project into the GitHub repo + publish branch
```

## How to reproduce
Open `logistic-regression-assignment.Rproj` in RStudio (or `cd` to this folder), then:
```r
for (f in c("01_generate_data", "02_read_clean", "03_explore",
            "04_models", "05_diagnostics", "06_present")) {
  source(file.path("scripts", paste0(f, ".R")))
}
```
To build the report (it re-runs scripts 02–06 itself):
```bash
cd report && quarto render logistic_regression.qmd
```
Requires Quarto ≥ 1.4, R ≥ 4.6 and the packages `tidyverse`, `janitor`, `broom`,
`patchwork`, `car`, `ResourceSelection`, `pROC`, `ggrepel`, `scales`,
`MASS`, `gt`, `gtsummary`, `knitr`. To install the exact versions used
(R 4.6.1), run `renv::restore()` from this folder; `renv.lock` lists them.

---

## Published versions
- **GitHub:** https://github.com/nadjwashokri/Logistic-Regression-Analysis-Assignment- (this project is in `logistic/`)
- **Report on Posit Connect Cloud:** https://01a29703-dac7-c9e4-c1d2-7ba74a29e387.share.connect.posit.cloud (Static Document, from the repo's `publish` branch)

To update both after a change:
```bash
cd report && quarto render logistic_regression.qmd && cd ..
bash tools/sync_to_repo.sh
git -C ../regression-analysis-assignment-repo push origin main publish
```
Then click **Republish** on the content page in Connect Cloud.

## Data generation

### Variables
| Variable | Type | Range / levels | Coding used in the analysis |
|---|---|---|---|
| `id` | integer | 1–400 | row identifier |
| `years_working` | continuous | 0–40 years | as is |
| `phys_activity` | continuous | 0–10 score | as is |
| `obesity` | binary | "not obese" / "obese" | 0 = not obese (**reference**), 1 = obese |
| `depression` | binary outcome | "not depressed" / "depressed" | 0 = not depressed, **1 = depressed** (event) |

The CSV stores the text labels from the brief; the 0/1 coding is applied when the data are read in.

### How the covariates were generated (`set.seed(2026)`, n = 400)
- **obesity** ~ Bernoulli(0.30), to give about 30% obese.
- **years_working** = 40 × Beta(2, 3). A Beta distribution is bounded, so every
  value falls in 0–40 without clamping (clamping would pile up values at 0 or 40).
  The shape is right-skewed with a mean of 16 years, like a working-age population.
- **phys_activity** = 10 × Beta(3, 2.5) if not obese (mean 5.45) and
  10 × Beta(2.5, 3) if obese (mean 4.55). This bounds the score to 0–10 and
  builds in a **mild correlation**: obese people are a little less active on
  average. This is realistic and gives the correlation and VIF checks
  something to show, without causing collinearity problems. The fairly flat
  shapes give a wide spread (SD ≈ 2), so the activity slope in each group,
  and therefore the interaction, can be estimated precisely enough.
- Both continuous variables are rounded to one decimal place.

### True outcome model
$$
\text{logit}\,P(\text{depressed}=1) = \beta_0 + \beta_1\,\text{years} + \beta_2\,\text{PA} + \beta_3\,\text{obese} + \beta_4\,(\text{PA}\times\text{obese})
$$
depression ~ Bernoulli(*p*), where *p* = inverse-logit of the linear predictor.

| Term | True β | Expected OR = exp(β) | Why this value |
|---|---:|---:|---|
| Intercept (β₀) | 0.75 | odds 2.12 (P ≈ 0.68) | Log-odds for a non-obese person with 0 years and 0 activity, a profile almost nobody has. Chosen so overall prevalence is ≈ 30% (target 25–35%). |
| years_working (β₁) | 0.03 | **1.03 per year** (1.35 per 10 years) | Small, steady rise in risk with cumulative job strain. Modest, as in occupational studies. |
| phys_activity (β₂) | −0.50 | **0.61 per point** (non-obese) | Exercise protects against depression: each extra point cuts the odds by about 39% in non-obese people. |
| obesity (β₃) | −0.90 | **0.41** (obese vs not, *at activity = 0 only*) | Not interpretable on its own (see below). Chosen so that at typical activity levels obese adults have about 3–5 times the odds of depression, in line with the literature. |
| phys_activity × obesity (β₄) | 0.45 | **1.57** (ratio of ORs) | **Effect modification:** activity protects *much less* in obese people (lower intensity, mobility limits, weight stigma during exercise). |

**Why these values (power).** The first version used β₄ = 0.20 with a narrower
activity spread. A simulation showed only ~22% power to detect the interaction
at n = 400, and it was not detected. Because the brief centres on the interaction,
the design was strengthened. With these values, a simulation (600 replicates,
same design, planted cases included) gives **~90% power** for β₄ at α = 0.05.
The planted cases pull the estimate of β₄ down by about 10–15% on average.

**Implied conditional odds ratios**
- Activity OR in **non-obese** = exp(β₂) = **0.61 per point**
- Activity OR in **obese** = exp(β₂ + β₄) = exp(−0.05) = **0.95 per point** (almost no protection)
- Obese vs not-obese OR depends on activity level: exp(β₃ + β₄·PA)

  | Activity score | 0 | 2.5 | 4.55 (obese mean) | 5.45 (non-obese mean) | 7.5 | 10 |
  |---|---:|---:|---:|---:|---:|---:|
  | OR obese vs not | 0.41 | 1.25 | 3.15 | 4.72 | 11.88 | 36.60 |

  Because of the interaction, **β₃ alone (OR 0.41) is the obesity effect only at
  activity = 0**, a value almost nobody has (min observed ≈ 0.2). It is *not*
  evidence that obesity is protective. The obesity gap widens as activity
  rises, because non-obese people gain much more from exercise. Values at the
  extremes (7.5, 10) rest on few obese people and are very uncertain.
  Keep this in mind when interpreting the main-effect term in Model 2.

### Planted unusual cases (ids 396–400)
To give the **Assess** step real outliers and influential points to find,
the last five rows were replaced with valid, in-range profiles whose outcome
contradicts the true model:

| id | years | PA | obesity | depression | true P(depressed) | Purpose |
|---:|---:|---:|---|---|---:|---|
| 396 | 1.0 | 9.8 | not obese | depressed | 0.02 | large residual |
| 397 | 0.5 | 9.5 | not obese | depressed | 0.02 | large residual |
| 398 | 39.5 | 0.2 | obese | not depressed | 0.74 | large residual |
| 399 | 39.0 | 9.7 | obese | not depressed | 0.63 | high leverage (rare obese + very active profile), likely influential on the interaction |
| 400 | 38.5 | 0.3 | obese | not depressed | 0.73 | large residual |

These are valid values, so range checks do not catch them. They should be
found by residual, leverage, Cook's distance and DFBETAS diagnostics, and they
form the basis of the sensitivity fit.

### Generation checks (output of `01_generate_data.R`)
| Check | Result |
|---|---|
| Rows | 400 |
| years_working range | 0.5 – 39.5 (none outside 0–40) |
| phys_activity range | 0.2 – 9.8 (none outside 0–10) |
| Missing values | 0 |
| % obese | 29.2% (117 / 400) |
| % depressed | 30.2% (121 / 400) |
