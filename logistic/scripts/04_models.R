# =============================================================================
# 04_models.R   (RREAAAPP: ASSUME + APPLY)
# -----------------------------------------------------------------------------
# Purpose : State the assumptions of binary logistic regression, then fit
#           (a) simple models, one predictor at a time (crude ORs)
#           (b) Model 1: multiple, main effects (adjusted ORs)
#           (c) Model 2: Model 1 + phys_activity x obesity interaction
# Inputs  : data/processed/depression_clean.rds
# Outputs : output/tables/assumptions.csv
#           output/tables/models_*.csv
#           output/models/*.rds   (fitted glm objects, used by 05_diagnostics.R)
# =============================================================================

source("scripts/00_setup.R")
dat <- load_clean()

# -----------------------------------------------------------------------------
# 1. ASSUME: distributional and structural assumptions
# -----------------------------------------------------------------------------
# Logistic regression assumes:
#   Y_i | x_i ~ Bernoulli(p_i), independently, with
#   logit(p_i) = log(p_i / (1 - p_i)) = x_i' beta
# i.e. the outcome is binomial (n = 1 trial per person), the LOG-ODDS is a
# linear function of the predictors, and the variance is fixed by the mean,
# Var(Y_i) = p_i (1 - p_i). NO normality of residuals and NO constant variance
# is assumed (unlike linear regression).
assumptions <- tribble(
  ~assumption, ~what_it_means, ~how_checked, ~where,
  "Binary outcome (Bernoulli/binomial distribution)",
  "Each Y is 0/1 with P(Y=1)=p; Var(Y)=p(1-p), so no normality or homoscedasticity assumed",
  "Outcome coding (2 levels only)", "02_read_clean.R",
  "Independence of observations",
  "One record per person; no clustering, repeated measures or matching",
  "Study design; residuals vs id (index) plot", "Design / 05_diagnostics.R",
  "Linearity in the logit",
  "Log-odds change linearly with each continuous predictor (years_working, phys_activity)",
  "Box-Tidwell test; empirical-logit (binned) and loess plots", "05_diagnostics.R",
  "No severe multicollinearity",
  "Predictors not highly inter-correlated, so coefficients are stable",
  "Correlation matrix; VIF / GVIF (< 5 acceptable)", "03_explore.R / 05_diagnostics.R",
  "No unduly influential observations",
  "No single case drives the estimates",
  "Std. Pearson residuals, leverage, Cook's D, DFBETAS", "05_diagnostics.R",
  "Correct model specification (nothing important left out)",
  "No missing interaction or curvature; adequate fit",
  "LR tests for extra terms; Hosmer-Lemeshow; calibration; binned residuals",
  "05_diagnostics.R",
  "Adequate sample size / events per variable",
  "Enough events for stable estimates (EPV >= 10); no (quasi-)separation",
  "EPV = events / parameters; check for huge SEs or fitted p of 0/1",
  "04_models.R"
)
save_tab(assumptions, "assumptions")

events <- sum(dat$depression_num)
epv <- tibble(
  events = events, non_events = nrow(dat) - events,
  params_model1 = 3, params_model2 = 4,
  epv_model1 = events / 3, epv_model2 = events / 4
)
save_tab(epv, "models_epv")

# -----------------------------------------------------------------------------
# 2. Helper: tidy table with beta, SE, z, p, OR and 95% CI (profile likelihood)
# -----------------------------------------------------------------------------
tidy_or <- function(fit, model_name) {
  ci <- suppressMessages(confint(fit))  # profile-likelihood CIs on log-odds scale
  tidy(fit) |>
    mutate(
      model    = model_name,
      ci_low   = ci[, 1], ci_high = ci[, 2],
      or       = exp(estimate),
      or_low   = exp(ci_low), or_high = exp(ci_high)
    ) |>
    transmute(model, term,
              beta = estimate, se = std.error, z = statistic, p = p.value,
              or, or_low, or_high)
}

fit_stats <- function(fit, model_name) {
  n      <- nobs(fit)
  dev    <- deviance(fit)
  dev0   <- fit$null.deviance
  cox_snell  <- 1 - exp((dev - dev0) / n)
  nagelkerke <- cox_snell / (1 - exp(-dev0 / n))
  p_hat <- fitted(fit); y <- fit$y
  tibble(
    model        = model_name,
    n            = n,
    k_params     = length(coef(fit)),
    loglik       = as.numeric(logLik(fit)),
    deviance     = dev,
    null_dev     = dev0,
    lr_chisq     = dev0 - dev,           # overall LR test vs intercept-only
    lr_df        = fit$df.null - fit$df.residual,
    lr_p         = pchisq(dev0 - dev, fit$df.null - fit$df.residual, lower.tail = FALSE),
    aic          = AIC(fit),
    bic          = BIC(fit),
    r2_mcfadden  = 1 - dev / dev0,
    r2_coxsnell  = cox_snell,
    r2_nagelkerke = nagelkerke,
    r2_tjur      = mean(p_hat[y == 1]) - mean(p_hat[y == 0]),
    auc          = as.numeric(pROC::auc(y, p_hat, quiet = TRUE))
  )
}

# -----------------------------------------------------------------------------
# 3. APPLY (a): simple logistic regressions (crude associations)
# -----------------------------------------------------------------------------
simple_formulas <- list(
  years_working = depression ~ years_working,
  phys_activity = depression ~ phys_activity,
  obesity       = depression ~ obesity
)
simple_fits <- map(simple_formulas, ~ glm(.x, family = binomial(link = "logit"),
                                          data = dat))

tab_simple <- imap(simple_fits, ~ tidy_or(.x, paste0("simple_", .y))) |>
  list_rbind()
save_tab(tab_simple, "models_simple")

stats_simple <- imap(simple_fits, ~ fit_stats(.x, paste0("simple_", .y))) |>
  list_rbind()

# -----------------------------------------------------------------------------
# 4. APPLY (b): Model 1, multiple logistic regression (main effects)
# -----------------------------------------------------------------------------
m1 <- glm(depression ~ years_working + phys_activity + obesity,
          family = binomial(link = "logit"), data = dat)

# -----------------------------------------------------------------------------
# 5. APPLY (c): Model 2, adds the phys_activity x obesity interaction
# -----------------------------------------------------------------------------
m2 <- glm(depression ~ years_working + phys_activity + obesity +
            phys_activity:obesity,
          family = binomial(link = "logit"), data = dat)

tab_m1 <- tidy_or(m1, "model1")
tab_m2 <- tidy_or(m2, "model2")
save_tab(tab_m1, "models_model1")
save_tab(tab_m2, "models_model2")

# Model fit statistics, all models
tab_fit <- bind_rows(stats_simple, fit_stats(m1, "model1"), fit_stats(m2, "model2"))
save_tab(tab_fit, "models_fit_stats")

# Model comparison: likelihood-ratio test Model 1 vs Model 2 (tests H4)
lrt <- anova(m1, m2, test = "LRT")
tab_lrt <- tibble(
  comparison = "Model 2 vs Model 1 (adds phys_activity:obesity)",
  dev_m1 = deviance(m1), dev_m2 = deviance(m2),
  lr_chisq = lrt$Deviance[2], df = lrt$Df[2], p = lrt$`Pr(>Chi)`[2],
  aic_m1 = AIC(m1), aic_m2 = AIC(m2), delta_aic = AIC(m2) - AIC(m1)
)
save_tab(tab_lrt, "models_lrt_m1_vs_m2")

# -----------------------------------------------------------------------------
# 6. Conditional (stratum-specific) effects from Model 2
# -----------------------------------------------------------------------------
# With an interaction, effects are reported as linear combinations of
# coefficients, with Wald 95% CIs from the variance-covariance matrix:
#   PA effect, not obese : b_pa
#   PA effect, obese     : b_pa + b_pa:obese
#   Obese vs not, at PA=a: b_obese + a * b_pa:obese
b <- coef(m2); V <- vcov(m2)
lincom <- function(L, label) {
  est <- sum(L * b); se <- sqrt(as.numeric(t(L) %*% V %*% L))
  tibble(effect = label, beta = est, se = se,
         z = est / se, p = 2 * pnorm(-abs(est / se)),
         or = exp(est), or_low = exp(est - 1.96 * se), or_high = exp(est + 1.96 * se))
}
L0 <- setNames(rep(0, length(b)), names(b))
nm_int <- "phys_activity:obesityobese"

cond <- list(
  lincom(replace(L0, "phys_activity", 1),
         "Physical activity (per point) | not obese"),
  lincom(replace(L0, c("phys_activity", nm_int), 1),
         "Physical activity (per point) | obese")
)
pa_levels <- c(2.5, round(mean(dat$phys_activity), 1), 7.5)
cond_ob <- map(pa_levels, \(a) {
  L <- L0; L["obesityobese"] <- 1; L[nm_int] <- a
  lincom(L, sprintf("Obese vs not obese | phys_activity = %.1f", a))
})
tab_cond <- bind_rows(cond, cond_ob)
save_tab(tab_cond, "models_model2_conditional_effects")

# -----------------------------------------------------------------------------
# 7. Save fitted models for the diagnostics script
# -----------------------------------------------------------------------------
write_rds(list(simple = simple_fits, m1 = m1, m2 = m2),
          file.path(dir_mod, "fitted_models.rds"))

# -----------------------------------------------------------------------------
# 8. Console report
# -----------------------------------------------------------------------------
show <- function(df) df |> mutate(across(where(is.numeric), ~ round(.x, 3))) |>
  print(width = Inf, n = Inf)
cat("\n== Events per variable ==\n");            show(epv)
cat("\n== Simple (crude) models ==\n");          show(tab_simple)
cat("\n== Model 1: main effects ==\n");          show(tab_m1)
cat("\n== Model 2: with interaction ==\n");      show(tab_m2)
cat("\n== Fit statistics ==\n");                 show(tab_fit)
cat("\n== LR test Model 1 vs Model 2 ==\n");     show(tab_lrt)
cat("\n== Model 2 conditional effects ==\n");    show(tab_cond)
