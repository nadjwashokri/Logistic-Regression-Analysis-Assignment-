# =============================================================================
# 01_generate_data.R
# -----------------------------------------------------------------------------
# Purpose : Simulate the dataset for the logistic regression assignment.
#           Outcome  : depression (binary)
#           Exposures: years_working, phys_activity, obesity,
#                      plus a true phys_activity x obesity interaction.
# Inputs  : none (simulation; set.seed(2026))
# Outputs : data/raw/depression_data.csv
# Run     : from the project root, `Rscript scripts/01_generate_data.R`
# Notes   : The true model and the reason for each coefficient are documented
#           in README.md ("Data generation"). This script only GENERATES and
#           CHECKS the data; no analysis is done here.
# =============================================================================

library(tidyverse)

set.seed(2026)
n <- 400

# -----------------------------------------------------------------------------
# 1. True parameters of the data-generating model
# -----------------------------------------------------------------------------
# logit P(depressed = 1) = b0 + b1*years_working + b2*phys_activity
#                          + b3*obese + b4*phys_activity*obese
true_beta <- c(
  b0_intercept    =  0.75, # log-odds for a non-obese person with 0 years and
                           # 0 activity; sets the overall prevalence near 30%
  b1_years        =  0.03, # OR 1.03 per year; ~1.35 per 10 years (job strain)
  b2_phys_act     = -0.50, # OR 0.61 per activity point in NON-obese (protective)
  b3_obese        = -0.90, # obese vs not AT ACTIVITY = 0 only (OR 0.41); at
                           # typical activity the obesity OR is ~3 (see README)
  b4_phys_x_obese =  0.45  # OR 1.57: activity is MUCH LESS protective if obese
)                          # -> activity OR among obese = exp(-0.50 + 0.45) = 0.95
# Parameters were chosen by a power simulation (600 replicates, same design,
# planted cases included): power to detect b4 at alpha = 0.05 is ~90%.
# An earlier version (b4 = 0.20, narrower activity spread) had only ~22%
# power and the interaction was not detected, so it was strengthened.

p_obese <- 0.30 # target prevalence of obesity

# -----------------------------------------------------------------------------
# 2. Covariates
# -----------------------------------------------------------------------------
# obesity: Bernoulli(0.30); 0 = not obese (reference), 1 = obese
# years_working: 40 * Beta(2, 3) -> bounded 0-40 by construction, right-skewed,
#   mean = 40 * 2/5 = 16 years (a working adult population)
# phys_activity: 10 * Beta(a, b) -> bounded 0-10 by construction.
#   Mild correlation with obesity: mean 5.45 if not obese, 4.55 if obese
#   (Beta(3, 2.5) vs Beta(2.5, 3)). These fairly flat shapes give a wide
#   spread (SD ~ 2), which makes the activity slopes, and so the interaction,
#   estimable with n = 400.
#   Bounded distributions avoid truncation/clamping spikes at 0, 10 or 40.
sim <- tibble(
  id            = 1:n,
  obese_num     = rbinom(n, size = 1, prob = p_obese),
  years_working = 40 * rbeta(n, shape1 = 2, shape2 = 3),
  phys_activity = if_else(
    obese_num == 1,
    10 * rbeta(n, shape1 = 2.5, shape2 = 3),
    10 * rbeta(n, shape1 = 3, shape2 = 2.5)
  )
) |>
  # Round to realistic recording precision (one decimal place)
  mutate(
    years_working = round(years_working, 1),
    phys_activity = round(phys_activity, 1)
  )

# -----------------------------------------------------------------------------
# 3. Outcome: depression from the true logistic model
# -----------------------------------------------------------------------------
sim <- sim |>
  mutate(
    eta = true_beta["b0_intercept"] +
      true_beta["b1_years"]        * years_working +
      true_beta["b2_phys_act"]     * phys_activity +
      true_beta["b3_obese"]        * obese_num +
      true_beta["b4_phys_x_obese"] * phys_activity * obese_num,
    p_true         = plogis(eta),               # inverse logit
    depression_num = rbinom(n, size = 1, prob = p_true)
  )

# -----------------------------------------------------------------------------
# 4. Planted unusual (but in-range) cases, ids 396-400
# -----------------------------------------------------------------------------
# These overwrite the last five simulated rows. Every value is valid
# (0-40, 0-10, binary), so range checks will NOT catch them; they are meant
# to be found later by residual / leverage / influence diagnostics.
planted <- tribble(
  ~id, ~years_working, ~phys_activity, ~obese_num, ~depression_num, ~why,
  396,  1.0, 9.8, 0, 1, "Very active, new worker, not obese, yet depressed",
  397,  0.5, 9.5, 0, 1, "Same profile as 396: low predicted risk, depressed",
  398, 39.5, 0.2, 1, 0, "Long service, inactive, obese, yet not depressed",
  399, 39.0, 9.7, 1, 0, "Rare combination (obese + very active) -> leverage",
  400, 38.5, 0.3, 1, 0, "Highest-risk profile, not depressed"
)

sim <- sim |>
  rows_update(select(planted, -why), by = "id") |>
  # recompute true probability for the overwritten rows (for the check only)
  mutate(
    eta = true_beta["b0_intercept"] +
      true_beta["b1_years"]        * years_working +
      true_beta["b2_phys_act"]     * phys_activity +
      true_beta["b3_obese"]        * obese_num +
      true_beta["b4_phys_x_obese"] * phys_activity * obese_num,
    p_true = plogis(eta)
  )

# -----------------------------------------------------------------------------
# 5. Final dataset with labelled categories (as stated in the brief)
# -----------------------------------------------------------------------------
# Stored as text labels; the analysis scripts recode to
# depression: 0 = not depressed, 1 = depressed
# obesity   : 0 = not obese (reference), 1 = obese
depression_data <- sim |>
  transmute(
    id,
    years_working,
    phys_activity,
    obesity    = if_else(obese_num == 1, "obese", "not obese"),
    depression = if_else(depression_num == 1, "depressed", "not depressed")
  )

write_csv(depression_data, "data/raw/depression_data.csv")

# -----------------------------------------------------------------------------
# 6. Checks (generation sanity checks only; not an analysis)
# -----------------------------------------------------------------------------
cat("\n== Rows x columns ==\n")
print(dim(depression_data))

cat("\n== Ranges of continuous variables ==\n")
depression_data |>
  summarise(across(
    c(years_working, phys_activity),
    list(min = min, max = max)
  )) |>
  print()

cat("\n== Out-of-range values (should both be 0) ==\n")
depression_data |>
  summarise(
    years_out_of_0_40 = sum(years_working < 0 | years_working > 40),
    pa_out_of_0_10    = sum(phys_activity < 0 | phys_activity > 10)
  ) |>
  print()

cat("\n== Missing values (should all be 0) ==\n")
print(colSums(is.na(depression_data)))

cat("\n== % obese (target ~30%) ==\n")
depression_data |> count(obesity) |> mutate(pct = round(100 * n / sum(n), 1)) |> print()

cat("\n== % depressed (target 25-35%) ==\n")
depression_data |> count(depression) |> mutate(pct = round(100 * n / sum(n), 1)) |> print()

cat("\n== Planted cases: true P(depressed) vs value assigned ==\n")
sim |>
  filter(id %in% planted$id) |>
  select(id, years_working, phys_activity, obese_num, depression_num, p_true) |>
  mutate(p_true = round(p_true, 3)) |>
  print()

# Hard stop if any specification is violated
stopifnot(
  nrow(depression_data) == 400,
  all(between(depression_data$years_working, 0, 40)),
  all(between(depression_data$phys_activity, 0, 10)),
  !anyNA(depression_data)
)
cat("\nAll checks passed. Data written to data/raw/depression_data.csv\n")
