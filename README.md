# regression-analysis-assignment

DrPH Semester 1 · Multivariable Analysis (Prof Kim) · **Logistic regression**
on simulated workplace data: is depression associated with years working,
physical activity and obesity, and does obesity modify the effect of physical
activity?

> All data in this repository are simulated. They contain no information about real people.

**Report (Posit Connect Cloud):** https://01a29703-dac7-c9e4-c1d2-7ba74a29e387.share.connect.posit.cloud

## Group members

| No. | Name | Matric number |
|---|---|---|
| 1 | Dr. Mohd Sharif bin Mohd Ali | 24203196 |
| 2 | Dr. Nurul Nadjwa binti Mohamed Shokri | 24203297 |
| 3 | Dr. Lailatul Nur binti Noor Azmi | 24203200 |
| 4 | Dr. Nur Ainatun Nadrah binti Mizam | 24203207 |

## Key finding

Physical activity is associated with lower odds of depression in non-obese
adults (OR 0.70 per point, 95% CI 0.60–0.81) but not in obese adults
(OR 0.98, 0.82–1.18); interaction OR 1.41 (1.11–1.79), p = 0.005. Moving from
low to high activity is associated with a 39-percentage-point lower predicted
probability of depression in non-obese adults and almost none in obese
adults. The interaction held in every sensitivity analysis.

## What is where

| Brief requirement | Location |
|---|---|
| R scripts for data generation | [`logistic/scripts/01_generate_data.R`](logistic/scripts/01_generate_data.R) |
| R scripts for analysis | [`logistic/scripts/`](logistic/scripts/) `02_read_clean.R` … `06_present.R` (shared setup in `00_setup.R`) |
| Raw data | [`logistic/data/raw/depression_data.csv`](logistic/data/raw/depression_data.csv) |
| Documentation of data generation | [`logistic/README.md`](logistic/README.md#data-generation): true coefficients, why each was chosen, expected ORs, power, planted unusual cases |
| Quarto document | [`logistic/report/logistic_regression.qmd`](logistic/report/logistic_regression.qmd) → rendered [`logistic_regression.html`](logistic/report/logistic_regression.html) |
| Tables and figures | [`logistic/output/`](logistic/output/) (CSV tables, PNG figures) |
| Package versions | [`logistic/renv.lock`](logistic/renv.lock) |
| Step-by-step plan and log | [`logistic/IMPLEMENTATION.md`](logistic/IMPLEMENTATION.md) |

Branches: `main` holds everything above; `publish` holds only the rendered
report (`index.html`), which Posit Connect Cloud serves as a static document.

## Reproduce

Requires R ≥ 4.6 and Quarto ≥ 1.4.

```bash
cd logistic
Rscript -e 'renv::restore()'                 # optional: install the exact package versions
Rscript scripts/01_generate_data.R           # regenerates data/raw (set.seed(2026), n = 400)
cd report && quarto render logistic_regression.qmd   # re-runs scripts 02–06, builds the report
```

## Use of AI

As the brief allows, code and text were drafted with an AI assistant (Claude)
under the group's direction and checked by the group. `logistic/CLAUDE.md`
holds the instructions given to the assistant.
