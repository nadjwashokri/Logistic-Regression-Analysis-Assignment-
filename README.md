# regression-analysis-assignment

DrPH Semester 1 · Multivariable Analysis (Prof Kim) · Group assignment on
linear and logistic regression with **simulated** workplace data.

> All data in this repository are simulated. They contain no information about real people.

## Group members

| No. | Name | Matric number |
|---|---|---|
| 1 | Dr. Mohd Sharif bin Mohd Ali | 24203196 |
| 2 | Dr. Nurul Nadjwa binti Mohamed Shokri | 24203297 |
| 3 | Dr. Lailatul Nur binti Noor Azmi | 24203200 |
| 4 | Dr. Nur Ainatun Nadrah binti Mizam | 24203207 |

## Contents

| Folder | Part | Status |
|---|---|---|
| [`logistic/`](logistic/) | Logistic regression: depression ~ years working + physical activity × obesity | Complete |
| [`linear/`](linear/) | Linear regression: quality of life | To be added |

## Logistic regression part

- Report source: [`logistic/report/logistic_regression.qmd`](logistic/report/logistic_regression.qmd)
- Rendered report: [`logistic/report/logistic_regression.html`](logistic/report/logistic_regression.html)
  (download and open in a browser), or online on Posit Connect Cloud: https://01a29703-dac7-c9e4-c1d2-7ba74a29e387.share.connect.posit.cloud
- Scripts, run in order from `logistic/`: `scripts/01_generate_data.R` … `scripts/06_present.R`
- Details: [`logistic/README.md`](logistic/README.md)

**Key finding:** physical activity is associated with lower odds of depression
in non-obese adults (OR 0.70 per point) but not in obese adults (OR 0.98);
interaction OR 1.41, p = 0.005, robust in all sensitivity analyses.

## Reproduce

```bash
cd logistic
Rscript scripts/01_generate_data.R          # regenerates data/raw (seed 2026)
cd report && quarto render logistic_regression.qmd   # re-runs scripts 02–06
```

Requires R ≥ 4.6 and Quarto ≥ 1.4; package list in `logistic/README.md`.

## Use of AI

Code and text were drafted with an AI assistant (Claude) under the group's
direction and checked by the group. `logistic/CLAUDE.md` holds the
instructions given to the assistant.
