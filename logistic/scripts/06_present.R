# =============================================================================
# 06_present.R   (RREAAAPP: PRESENT)
# -----------------------------------------------------------------------------
# Purpose : Produce what a reader will actually see:
#           (1) interaction plot: predicted P(depression) vs physical activity,
#               by obesity, for Model 2 (and Model 1 for comparison)
#           (2) forest plot of odds ratios (crude, adjusted, within-group)
#           (3) predicted risks for typical profiles (practical significance)
#           (4) true simulation values vs Model 2 estimates
#           (5) sensitivity fits: without influential points, without the
#               planted cases, with a quadratic for years, leave-one-out
# Inputs  : data/processed/depression_clean.rds, output/models/fitted_models.rds,
#           output/tables/diag_influence_all.csv (from 05_diagnostics.R)
# Outputs : output/figures/present_*.png, output/tables/present_*.csv
# =============================================================================

source("scripts/00_setup.R")
dat  <- load_clean()
fits <- read_rds(file.path(dir_mod, "fitted_models.rds"))
m1 <- fits$m1
m2 <- fits$m2
col_aqua <- "#00b894" # third categorical slot of the validated palette

years_ref <- round(mean(dat$years_working), 1)  # covariate held at its mean

# -----------------------------------------------------------------------------
# 1. Interaction plot: predicted probability with 95% CI
# -----------------------------------------------------------------------------
# CIs are built on the link (log-odds) scale and back-transformed, so they
# stay inside 0-1. Lines are drawn only over the activity range observed in
# each group (no extrapolation).
pa_range <- dat |>
  group_by(obesity) |>
  summarise(lo = min(phys_activity), hi = max(phys_activity))

grid <- pa_range |>
  rowwise() |>
  reframe(obesity, phys_activity = seq(lo, hi, length.out = 100)) |>
  mutate(years_working = years_ref)

predict_ci <- function(fit, newdata, label) {
  pr <- predict(fit, newdata, type = "link", se.fit = TRUE)
  newdata |>
    mutate(model = label,
           p     = plogis(pr$fit),
           lo    = plogis(pr$fit - 1.96 * pr$se.fit),
           hi    = plogis(pr$fit + 1.96 * pr$se.fit))
}
pred <- bind_rows(
  predict_ci(m1, grid, "Model 1: no interaction"),
  predict_ci(m2, grid, "Model 2: with interaction")
) |>
  mutate(model = factor(model, levels = c("Model 2: with interaction",
                                          "Model 1: no interaction")))
save_tab(pred, "present_predicted_curves")

end_labels <- pred |>
  filter(model == "Model 2: with interaction") |>
  group_by(obesity) |>
  slice_max(phys_activity, n = 1)

interaction_plot <- function(d, labels = NULL) {
  g <- ggplot(d, aes(phys_activity, p, colour = obesity, fill = obesity)) +
    geom_ribbon(aes(ymin = lo, ymax = hi), alpha = 0.15, colour = NA) +
    geom_line(linewidth = 1) +
    geom_rug(data = dat, aes(x = phys_activity, colour = obesity),
             inherit.aes = FALSE, sides = "b", alpha = 0.35, length = unit(0.025, "npc")) +
    scale_colour_manual(values = pal_obesity, name = NULL) +
    scale_fill_manual(values = pal_obesity, name = NULL) +
    scale_y_continuous(labels = scales::percent, limits = c(0, 1),
                       breaks = seq(0, 1, 0.2)) +
    scale_x_continuous(breaks = 0:10, limits = c(0, 10.8)) +
    labs(x = "Physical activity score (0-10)",
         y = "Predicted probability of depression")
  if (!is.null(labels)) {
    g <- g + geom_text(data = labels, aes(label = obesity), hjust = -0.1,
                       size = 3.6, show.legend = FALSE)
  }
  g
}

# 1a. Main figure: Model 2 only
p_int <- interaction_plot(filter(pred, model == "Model 2: with interaction"),
                          end_labels) +
  labs(title = "Predicted probability of depression by physical activity and obesity",
       subtitle = sprintf("Model 2; years working held at the mean (%.1f years); band = 95%% CI; ticks = observed scores",
                          years_ref))
save_fig(p_int, "present_interaction_plot", width = 8, height = 5)

# 1b. Comparison: Model 1 vs Model 2
p_int_cmp <- interaction_plot(pred) +
  facet_wrap(~ model) +
  labs(title = "What the interaction changes",
       subtitle = sprintf("Model 1 forces parallel lines on the log-odds scale; Model 2 lets the slopes differ (years working = %.1f)",
                          years_ref))
save_fig(p_int_cmp, "present_interaction_m1_vs_m2", width = 10, height = 4.6)

# -----------------------------------------------------------------------------
# 2. Forest plot of odds ratios
# -----------------------------------------------------------------------------
tab_simple <- read_csv(file.path(dir_tab, "models_simple.csv"), show_col_types = FALSE)
tab_m1     <- read_csv(file.path(dir_tab, "models_model1.csv"), show_col_types = FALSE)
tab_cond   <- read_csv(file.path(dir_tab, "models_model2_conditional_effects.csv"),
                       show_col_types = FALSE)

lab_term <- c(years_working = "Years working (per year)",
              phys_activity = "Physical activity (per point)",
              obesityobese  = "Obese vs not obese")
forest_df <- bind_rows(
  tab_simple |> filter(term != "(Intercept)") |>
    transmute(effect = lab_term[term], source = "Crude", or, or_low, or_high),
  tab_m1 |> filter(term != "(Intercept)") |>
    transmute(effect = lab_term[term], source = "Model 1 (adjusted)", or, or_low, or_high),
  tab_cond |>
    transmute(effect = effect |>
                str_replace(" \\(per point\\) \\| not obese", " (per point): not obese") |>
                str_replace(" \\(per point\\) \\| obese", " (per point): obese") |>
                str_replace("Obese vs not obese \\| phys_activity = ", "Obese vs not obese: activity = "),
              source = "Model 2 (within group)", or, or_low, or_high)
) |>
  mutate(
    domain = case_when(str_detect(effect, "^Years") ~ "Years working",
                       str_detect(effect, "^Physical") ~ "Physical activity",
                       TRUE ~ "Obesity"),
    domain = factor(domain, levels = c("Physical activity", "Obesity", "Years working")),
    source = factor(source, levels = c("Crude", "Model 1 (adjusted)", "Model 2 (within group)")),
    row_label = if_else(source == "Model 2 (within group)", effect, as.character(source))
  )
save_tab(forest_df, "present_forest_data")

pal_source <- c("Crude" = col_grey, "Model 1 (adjusted)" = col_blue,
                "Model 2 (within group)" = col_orange)
p_forest <- forest_df |>
  mutate(row_label = fct_rev(fct_inorder(row_label))) |>
  ggplot(aes(or, row_label, colour = source)) +
  geom_vline(xintercept = 1, linetype = "dashed", colour = col_grey) +
  geom_errorbar(aes(xmin = or_low, xmax = or_high), width = 0.2, linewidth = 0.7,
                orientation = "y") +
  geom_point(size = 2.8) +
  geom_text(aes(x = 90, label = sprintf("%.2f (%.2f-%.2f)", or, or_low, or_high)),
            hjust = 1, size = 3.1, colour = col_text) +
  facet_grid(domain ~ ., scales = "free_y", space = "free_y") +
  scale_x_log10(breaks = c(0.5, 0.7, 1, 1.5, 2, 3, 5, 10),
                limits = c(0.45, 90)) +
  scale_colour_manual(values = pal_source, name = NULL) +
  labs(title = "Odds ratios for depression: crude, adjusted, and within obesity groups",
       subtitle = "Points = OR; bars = 95% CI; log scale. Model 2 rows are effects within each group.",
       x = "Odds ratio (log scale)", y = NULL) +
  theme(strip.text.y = element_text(angle = 0, hjust = 0),
        panel.grid.major.y = element_blank())
save_fig(p_forest, "present_forest_plot", width = 9.5, height = 6)

# -----------------------------------------------------------------------------
# 3. Practical significance: predicted risk for typical profiles
# -----------------------------------------------------------------------------
# Profiles: low (2), middle (5) and high (8) activity x obesity, years at mean.
# Risk differences get 95% CIs by simulation from the sampling distribution
# of the Model 2 coefficients (multivariate normal, 10,000 draws).
profiles <- expand_grid(phys_activity = c(2, 5, 8),
                        obesity = factor(c("not obese", "obese"),
                                         levels = levels(dat$obesity))) |>
  mutate(years_working = years_ref)
risk <- predict_ci(m2, profiles, "Model 2")

set.seed(2026)
draws <- MASS::mvrnorm(10000, coef(m2), vcov(m2))
X  <- model.matrix(delete.response(terms(m2)), profiles)
P  <- plogis(X %*% t(draws))         # rows = profiles, cols = draws
idx <- function(pa, ob) which(profiles$phys_activity == pa & profiles$obesity == ob)
rd <- function(a, b) {
  d <- P[a, ] - P[b, ]
  tibble(rd = mean(d), rd_lo = quantile(d, 0.025), rd_hi = quantile(d, 0.975))
}
risk_diff <- bind_rows(
  # obese minus not obese at each activity level
  map(c(2, 5, 8), \(pa) rd(idx(pa, "obese"), idx(pa, "not obese")) |>
        mutate(comparison = sprintf("Obese minus not obese, activity = %d", pa))),
  # high (8) minus low (2) activity within each group
  map(c("not obese", "obese"), \(ob) rd(idx(8, ob), idx(2, ob)) |>
        mutate(comparison = sprintf("Activity 8 minus 2, %s", ob)))
) |>
  relocate(comparison)
save_tab(risk, "present_predicted_risk_profiles")
save_tab(risk_diff, "present_risk_differences")

# -----------------------------------------------------------------------------
# 4. Truth vs estimate (Model 2)
# -----------------------------------------------------------------------------
truth <- tibble(
  term = c("(Intercept)", "years_working", "phys_activity", "obesityobese",
           "phys_activity:obesityobese"),
  true_beta = c(0.75, 0.03, -0.50, -0.90, 0.45)
)
ci_m2 <- suppressMessages(confint(m2))
truth_tab <- truth |>
  mutate(estimate = coef(m2)[term],
         se       = sqrt(diag(vcov(m2)))[term],
         ci_low   = ci_m2[term, 1],
         ci_high  = ci_m2[term, 2],
         bias     = estimate - true_beta,
         covered  = true_beta >= ci_low & true_beta <= ci_high)
save_tab(truth_tab, "present_truth_vs_estimate")

# -----------------------------------------------------------------------------
# 5. Sensitivity analysis
# -----------------------------------------------------------------------------
infl_all <- read_csv(file.path(dir_tab, "diag_influence_all.csv"), show_col_types = FALSE)
ids_3crit   <- infl_all |> filter(n_criteria >= 3) |> pull(id)
ids_planted <- 396:400

f2 <- formula(m2)
sens_fits <- list(
  "Main: Model 2, all data"               = m2,
  "S1: drop obs meeting >= 3 criteria"    = glm(f2, binomial, filter(dat, !id %in% ids_3crit)),
  "S2: drop ids 396-400 (planted cases)"  = glm(f2, binomial, filter(dat, !id %in% ids_planted)),
  "S3: add quadratic years working"       = update(m2, . ~ . + I(years_working^2))
)

summ_fit <- function(fit, label) {
  b <- coef(fit); V <- vcov(fit)
  nm_i <- "phys_activity:obesityobese"
  pa_mean <- mean(dat$phys_activity)
  lc <- function(L) {
    est <- sum(L * b[names(L)]); se <- sqrt(as.numeric(t(L) %*% V[names(L), names(L)] %*% L))
    c(or = exp(est), lo = exp(est - 1.96 * se), hi = exp(est + 1.96 * se))
  }
  int <- coef(summary(fit))[nm_i, ]
  tibble(
    analysis      = label,
    n             = nobs(fit),
    beta_int      = int[["Estimate"]],
    se_int        = int[["Std. Error"]],
    p_int         = int[["Pr(>|z|)"]],
    or_int        = exp(int[["Estimate"]]),
    or_pa_nonob   = lc(c(phys_activity = 1))[["or"]],
    or_pa_nonob_lo = lc(c(phys_activity = 1))[["lo"]],
    or_pa_nonob_hi = lc(c(phys_activity = 1))[["hi"]],
    or_pa_ob      = lc(c(phys_activity = 1, `phys_activity:obesityobese` = 1))[["or"]],
    or_pa_ob_lo   = lc(c(phys_activity = 1, `phys_activity:obesityobese` = 1))[["lo"]],
    or_pa_ob_hi   = lc(c(phys_activity = 1, `phys_activity:obesityobese` = 1))[["hi"]],
    or_ob_mean    = lc(setNames(c(1, pa_mean), c("obesityobese", nm_i)))[["or"]],
    or_years      = exp(b[["years_working"]]),
    p_years       = coef(summary(fit))["years_working", "Pr(>|z|)"],
    aic           = AIC(fit)
  )
}
tab_sens <- imap(sens_fits, \(f, lab) summ_fit(f, lab)) |> list_rbind()
save_tab(tab_sens, "present_sensitivity")

# Leave-one-out: refit Model 2 400 times, each time without one observation,
# to see how far any single case can move the interaction estimate.
loo <- map(dat$id, \(i) {
  f <- glm(f2, binomial, filter(dat, id != i))
  s <- coef(summary(f))["phys_activity:obesityobese", ]
  tibble(id = i, beta_int = s[["Estimate"]], p_int = s[["Pr(>|z|)"]])
}) |> list_rbind()
save_tab(loo, "present_leave_one_out")
tab_loo <- loo |>
  summarise(min_beta = min(beta_int), max_beta = max(beta_int),
            id_min = id[which.min(beta_int)], id_max = id[which.max(beta_int)],
            max_p = max(p_int), n_p_over_05 = sum(p_int >= 0.05))
save_tab(tab_loo, "present_leave_one_out_summary")

# Sensitivity figure: interaction OR and within-group activity ORs per analysis
sens_long <- tab_sens |>
  transmute(analysis,
            `not obese` = or_pa_nonob, `not obese_lo` = or_pa_nonob_lo, `not obese_hi` = or_pa_nonob_hi,
            obese = or_pa_ob, obese_lo = or_pa_ob_lo, obese_hi = or_pa_ob_hi) |>
  pivot_longer(-analysis) |>
  separate_wider_delim(name, "_", names = c("obesity", "stat"), too_few = "align_start") |>
  mutate(stat = replace_na(stat, "or")) |>
  pivot_wider(names_from = stat, values_from = value) |>
  mutate(analysis = fct_rev(fct_inorder(analysis)))

true_pa <- tibble(obesity = c("not obese", "obese"), or = exp(c(-0.50, -0.50 + 0.45)))
p_sens <- ggplot(sens_long, aes(or, analysis, colour = obesity)) +
  geom_vline(xintercept = 1, linetype = "dashed", colour = col_grey) +
  geom_vline(data = true_pa, aes(xintercept = or, colour = obesity),
             linetype = "dotted", linewidth = 0.7, show.legend = FALSE) +
  geom_errorbar(aes(xmin = lo, xmax = hi), width = 0.2, linewidth = 0.7,
                orientation = "y", position = position_dodge(width = 0.5)) +
  geom_point(size = 2.8, position = position_dodge(width = 0.5)) +
  scale_colour_manual(values = pal_obesity, name = NULL) +
  scale_x_log10(breaks = c(0.5, 0.6, 0.7, 0.8, 1, 1.2, 1.4)) +
  labs(title = "Sensitivity analysis: OR per physical-activity point, by obesity",
       subtitle = "Points = OR; bars = 95% CI; dotted lines = true simulation values (0.61, 0.95); log scale",
       x = "Odds ratio per activity point (log scale)", y = NULL)
save_fig(p_sens, "present_sensitivity", width = 8.5, height = 4)

# -----------------------------------------------------------------------------
# 6. Console report
# -----------------------------------------------------------------------------
show <- function(df) df |> mutate(across(where(is.numeric), ~ round(.x, 3))) |>
  print(width = Inf, n = Inf)
cat("\n== Predicted risk (Model 2, years =", years_ref, ") ==\n"); show(select(risk, phys_activity, obesity, p, lo, hi))
cat("\n== Risk differences ==\n"); show(risk_diff)
cat("\n== Truth vs estimate ==\n"); show(truth_tab)
cat("\n== Sensitivity ==\n"); show(tab_sens)
cat("\n== Leave-one-out (interaction) ==\n"); show(tab_loo)
cat("\nIds with >= 3 criteria:", ids_3crit, "\n")
