# =============================================================================
# 05_diagnostics.R   (RREAAAPP: ASSESS)
# -----------------------------------------------------------------------------
# Purpose : Check the fitted models against their assumptions, look for what
#           the model left out, and list outliers and influential points.
#           Model 2 (the interaction model asked for in the brief) is the main
#           model assessed; Model 1 is checked where the check is about the
#           main-effects structure (Box-Tidwell, VIF).
#           Nothing is removed here; the sensitivity fit is done in Present.
# Inputs  : data/processed/depression_clean.rds, output/models/fitted_models.rds
# Outputs : output/tables/diag_*.csv, output/figures/diag_*.png
#
# Cut-offs (agreed "common rules"; n = 400, p = number of coefficients):
#   |standardised Pearson residual| > 2 (> 3 = extreme)
#   leverage (hat value) > 2p/n
#   Cook's distance > 4/n
#   |DFBETAS| > 2/sqrt(n)
# =============================================================================

source("scripts/00_setup.R")
suppressPackageStartupMessages(library(car))

dat  <- load_clean()
fits <- read_rds(file.path(dir_mod, "fitted_models.rds"))
m1 <- fits$m1
m2 <- fits$m2
n  <- nrow(dat)

# -----------------------------------------------------------------------------
# 1. Linearity in the logit
# -----------------------------------------------------------------------------
# 1a. Box-Tidwell: add x*ln(x) for each continuous predictor to Model 1.
#     A significant x*ln(x) term means the logit is not linear in x.
#     x + 1 is used so that ln() is defined for values at or near 0.
dat_bt <- dat |>
  mutate(yw1 = years_working + 1, pa1 = phys_activity + 1,
         yw_ln = yw1 * log(yw1), pa_ln = pa1 * log(pa1))
bt_fit <- glm(depression ~ years_working + phys_activity + obesity + yw_ln + pa_ln,
              family = binomial, data = dat_bt)
tab_bt <- tidy(bt_fit) |>
  filter(term %in% c("yw_ln", "pa_ln")) |>
  transmute(variable = if_else(term == "yw_ln", "years_working", "phys_activity"),
            term = paste0(variable, " x ln(", variable, ")"),
            beta = estimate, se = std.error, z = statistic, p = p.value,
            conclusion = if_else(p < 0.05, "Non-linear logit (violation)",
                                 "No evidence against linearity"))
save_tab(tab_bt, "diag_box_tidwell")

# 1b. Empirical logit plot: deciles of each predictor, log-odds of observed
#     proportion (with 0.5 correction), against the decile mean, + loess.
emp_logit <- dat |>
  pivot_longer(c(years_working, phys_activity), names_to = "variable", values_to = "x") |>
  group_by(variable) |>
  mutate(bin = ntile(x, 10)) |>
  group_by(variable, bin) |>
  summarise(x = mean(x), events = sum(depression_num), n = n(), .groups = "drop") |>
  mutate(logit = log((events + 0.5) / (n - events + 0.5)))

p_lin <- ggplot(emp_logit, aes(x, logit)) +
  geom_smooth(method = "lm", formula = y ~ x, se = FALSE, colour = col_grey,
              linetype = "dashed", linewidth = 0.6) +
  geom_smooth(method = "loess", formula = y ~ x, se = FALSE, colour = col_blue,
              linewidth = 0.8, span = 1) +
  geom_point(size = 2.5, colour = col_blue) +
  facet_wrap(~ variable, scales = "free_x",
             labeller = as_labeller(c(phys_activity = "Physical activity",
                                      years_working = "Years working"))) +
  labs(title = "Linearity in the logit: empirical log-odds by decile",
       subtitle = "Points = deciles; blue = loess; dashed = straight line",
       x = "Mean value within decile", y = "Empirical log-odds of depression")
save_fig(p_lin, "diag_linearity_logit", width = 9, height = 4)

# -----------------------------------------------------------------------------
# 2. Independence
# -----------------------------------------------------------------------------
# Justified by design (one record per person, no clustering). As a visual
# check, standardised residuals against row order should show no pattern.
res_df <- dat |>
  mutate(
    fitted     = fitted(m2),
    resid_dev  = residuals(m2, type = "deviance"),
    resid_pear = residuals(m2, type = "pearson"),
    std_pear   = rstandard(m2, type = "pearson"),
    std_dev    = rstandard(m2, type = "deviance"),
    leverage   = hatvalues(m2),
    cooks      = cooks.distance(m2)
  )

p_idx <- ggplot(res_df, aes(id, std_pear)) +
  geom_hline(yintercept = c(-2, 2), linetype = "dashed", colour = col_grey) +
  geom_hline(yintercept = c(-3, 3), linetype = "dotted", colour = col_grey) +
  geom_point(aes(colour = depression), alpha = 0.7, size = 1.6) +
  scale_colour_manual(values = pal_depression, name = NULL) +
  labs(title = "Standardised Pearson residuals by observation order (Model 2)",
       subtitle = "No trend or clustering expected if observations are independent",
       x = "id (row order)", y = "Standardised Pearson residual")
save_fig(p_idx, "diag_residuals_index")

# Runs test on the sign of residuals in row order (randomness check).
# Caution: in logistic regression the residual sign IS the outcome (y = 1 ->
# positive, y = 0 -> negative), so this is a runs test on the outcome sequence.
# It is only informative if row order carries meaning (time, site, interviewer).
# Here id is an arbitrary simulation index, so a small p-value is a chance
# finding (~1% of random orderings give p < 0.01), not evidence of dependence.
# Independence rests on the design: one record per person, no clustering.
signs <- sign(res_df$resid_pear)
runs  <- 1 + sum(signs[-1] != signs[-n])
n_pos <- sum(signs > 0); n_neg <- sum(signs < 0)
mu_r  <- 2 * n_pos * n_neg / n + 1
var_r <- 2 * n_pos * n_neg * (2 * n_pos * n_neg - n) / (n^2 * (n - 1))
tab_runs <- tibble(runs = runs, expected = mu_r,
                   z = (runs - mu_r) / sqrt(var_r),
                   p = 2 * pnorm(-abs((runs - mu_r) / sqrt(var_r))))
save_tab(tab_runs, "diag_runs_test")

# -----------------------------------------------------------------------------
# 3. Multicollinearity
# -----------------------------------------------------------------------------
# Model 1: ordinary VIF. Model 2: VIFs are inflated by construction because
# phys_activity and phys_activity:obesity share information ("structural"
# collinearity); centring phys_activity shows how much of it is removable.
vif_m1 <- vif(m1)
vif_m2 <- suppressMessages(vif(m2, type = "terms"))
dat_c  <- dat |> mutate(pa_c = phys_activity - mean(phys_activity))
m2_c   <- glm(depression ~ years_working + pa_c * obesity, family = binomial, data = dat_c)
vif_m2c <- suppressMessages(vif(m2_c, type = "terms"))

tab_vif <- bind_rows(
  tibble(model = "Model 1", term = names(vif_m1), vif = unname(vif_m1)),
  tibble(model = "Model 2 (raw)", term = names(vif_m2), vif = unname(vif_m2)),
  tibble(model = "Model 2 (phys_activity centred)", term = names(vif_m2c),
         vif = unname(vif_m2c))
) |>
  mutate(flag = case_when(vif >= 10 ~ "high (>=10)", vif >= 5 ~ "moderate (5-10)",
                          TRUE ~ "ok (<5)"))
save_tab(tab_vif, "diag_vif")

# -----------------------------------------------------------------------------
# 4. Goodness of fit and calibration (Model 2)
# -----------------------------------------------------------------------------
hl <- ResourceSelection::hoslem.test(m2$y, fitted(m2), g = 10)
tab_hl <- tibble(model = "Model 2", chisq = unname(hl$statistic),
                 df = unname(hl$parameter), p = hl$p.value)
hl1 <- ResourceSelection::hoslem.test(m1$y, fitted(m1), g = 10)
tab_hl <- bind_rows(tibble(model = "Model 1", chisq = unname(hl1$statistic),
                           df = unname(hl1$parameter), p = hl1$p.value), tab_hl)
save_tab(tab_hl, "diag_hosmer_lemeshow")

calib <- res_df |>
  mutate(bin = ntile(fitted, 10)) |>
  group_by(bin) |>
  summarise(pred = mean(fitted), obs = mean(depression_num), n = n(),
            se = sqrt(obs * (1 - obs) / n), .groups = "drop")
save_tab(calib, "diag_calibration_deciles")

p_cal <- ggplot(calib, aes(pred, obs)) +
  geom_abline(slope = 1, intercept = 0, linetype = "dashed", colour = col_grey) +
  geom_errorbar(aes(ymin = pmax(obs - 1.96 * se, 0), ymax = pmin(obs + 1.96 * se, 1)),
                width = 0, colour = col_blue, alpha = 0.6) +
  geom_point(size = 2.6, colour = col_blue) +
  coord_equal(xlim = c(0, 1), ylim = c(0, 1)) +
  scale_x_continuous(labels = scales::percent) +
  scale_y_continuous(labels = scales::percent) +
  labs(title = "Calibration (Model 2)",
       subtitle = sprintf("Deciles of predicted risk; Hosmer-Lemeshow p = %s",
                          fmt_p(hl$p.value)),
       x = "Mean predicted probability", y = "Observed proportion depressed")
save_fig(p_cal, "diag_calibration", width = 5.5, height = 5.5)

# Binned residual plot (Gelman & Hill): mean residual within bins of fitted
# values should stay inside +/- 2 SE bands.
binres <- res_df |>
  mutate(bin = ntile(fitted, 20), raw = depression_num - fitted) |>
  group_by(bin) |>
  summarise(fitted = mean(fitted), resid = mean(raw), n = n(),
            band = 2 * sqrt(mean(fitted * (1 - fitted)) / n), .groups = "drop")
p_binres <- ggplot(binres, aes(fitted, resid)) +
  geom_line(aes(y = band), colour = col_grey, linetype = "dashed") +
  geom_line(aes(y = -band), colour = col_grey, linetype = "dashed") +
  geom_hline(yintercept = 0, colour = col_grey) +
  geom_point(size = 2.4, colour = col_blue) +
  labs(title = "Binned residuals (Model 2)",
       subtitle = sprintf("%d of %d bins outside the ±2 SE band (about 1 expected)",
                          sum(abs(binres$resid) > binres$band), nrow(binres)),
       x = "Mean fitted probability (20 bins)", y = "Mean residual (observed - fitted)")
save_fig(p_binres, "diag_binned_residuals")

# -----------------------------------------------------------------------------
# 5. What the model left out: does adding a term improve Model 2?
# -----------------------------------------------------------------------------
extra_terms <- c(
  "Quadratic years_working"        = "I(years_working^2)",
  "Quadratic phys_activity"        = "I(phys_activity^2)",
  "years_working x obesity"        = "years_working:obesity",
  "years_working x phys_activity"  = "years_working:phys_activity"
)
tab_left_out <- imap(extra_terms, \(tm, label) {
  m_ext <- update(m2, as.formula(paste(". ~ . +", tm)))
  a <- anova(m2, m_ext, test = "LRT")
  tibble(added_term = label, lr_chisq = a$Deviance[2], df = a$Df[2],
         p = a$`Pr(>Chi)`[2], delta_aic = AIC(m_ext) - AIC(m2))
}) |> list_rbind()
save_tab(tab_left_out, "diag_omitted_terms")

# -----------------------------------------------------------------------------
# 6. Outliers, leverage and influence (Model 2)
# -----------------------------------------------------------------------------
p_coef   <- length(coef(m2))
cut_lev  <- 2 * p_coef / n
cut_cook <- 4 / n
cut_dfb  <- 2 / sqrt(n)

dfb <- as_tibble(dfbetas(m2), .name_repair = "minimal")
names(dfb) <- paste0("dfb_", c("intercept", "years", "pa", "obese", "pa_x_obese"))

infl <- bind_cols(res_df, dfb) |>
  mutate(
    max_abs_dfb  = pmax(abs(dfb_intercept), abs(dfb_years), abs(dfb_pa),
                        abs(dfb_obese), abs(dfb_pa_x_obese)),
    flag_resid   = abs(std_pear) > 2,
    flag_extreme = abs(std_pear) > 3,
    flag_lev     = leverage > cut_lev,
    flag_cook    = cooks > cut_cook,
    flag_dfb     = max_abs_dfb > cut_dfb,
    n_criteria   = flag_resid + flag_lev + flag_cook + flag_dfb
  )

tab_counts <- infl |>
  summarise(
    `|std resid| > 2`         = sum(flag_resid),
    `|std resid| > 3`         = sum(flag_extreme),
    `leverage > 2p/n`         = sum(flag_lev),
    `Cook's D > 4/n`          = sum(flag_cook),
    `any |DFBETAS| > 2/sqrt(n)` = sum(flag_dfb),
    `>= 3 criteria`           = sum(n_criteria >= 3)
  ) |>
  pivot_longer(everything(), names_to = "criterion", values_to = "n_obs") |>
  mutate(cutoff = c("2", "3", sprintf("%.3f", cut_lev), sprintf("%.3f", cut_cook),
                    sprintf("%.3f", cut_dfb), ""))
save_tab(tab_counts, "diag_influence_counts")

tab_infl <- infl |>
  filter(n_criteria >= 2 | flag_extreme) |>
  arrange(desc(cooks)) |>
  select(id, years_working, phys_activity, obesity, depression, fitted,
         std_pear, leverage, cooks, starts_with("dfb_"), max_abs_dfb,
         n_criteria) |>
  mutate(across(where(is.double), ~ round(.x, 3)))
save_tab(tab_infl, "diag_influential_points")
save_tab(select(infl, id, fitted:cooks, starts_with("dfb_"), max_abs_dfb,
                starts_with("flag_"), n_criteria),
         "diag_influence_all")

# 6a. Influence plot: leverage vs std residual, bubble size = Cook's D
lab_ids <- union(tab_infl |> slice_max(cooks, n = 8) |> pull(id),
                 infl |> slice_max(leverage, n = 2) |> pull(id))  # + top leverage
p_infl <- ggplot(infl, aes(leverage, std_pear)) +
  geom_hline(yintercept = c(-2, 2), linetype = "dashed", colour = col_grey) +
  geom_vline(xintercept = cut_lev, linetype = "dashed", colour = col_grey) +
  geom_point(aes(size = cooks, colour = depression), alpha = 0.6) +
  ggrepel::geom_text_repel(data = filter(infl, id %in% lab_ids), aes(label = id),
                           size = 3.2, colour = col_text, min.segment.length = 0,
                           box.padding = 0.5, seed = 2026) +
  scale_colour_manual(values = pal_depression, name = NULL) +
  scale_size_area(max_size = 9, name = "Cook's D") +
  labs(title = "Influence plot (Model 2)",
       subtitle = sprintf("Dashed lines: std. residual = ±2, leverage = 2p/n = %.3f; labels = top 8 Cook's D + top 2 leverage",
                          cut_lev),
       x = "Leverage (hat value)", y = "Standardised Pearson residual") +
  theme(legend.position = "right")
save_fig(p_infl, "diag_influence_plot", width = 8, height = 5)

# 6b. Cook's distance index plot
p_cook <- ggplot(infl, aes(id, cooks)) +
  geom_segment(aes(xend = id, yend = 0), colour = col_blue, linewidth = 0.4) +
  geom_hline(yintercept = cut_cook, linetype = "dashed", colour = col_orange) +
  ggrepel::geom_text_repel(data = filter(infl, id %in% lab_ids), aes(label = id),
                           size = 3.2, colour = col_text, seed = 2026) +
  labs(title = "Cook's distance (Model 2)",
       subtitle = sprintf("Dashed line: 4/n = %.3f", cut_cook),
       x = "id", y = "Cook's distance")
save_fig(p_cook, "diag_cooks_distance")

# 6c. DFBETAS for each coefficient
dfb_long <- infl |>
  select(id, starts_with("dfb_")) |>
  pivot_longer(-id, names_to = "coef", values_to = "dfbetas") |>
  mutate(coef = factor(coef, levels = names(dfb),
                       labels = c("Intercept", "years_working", "phys_activity",
                                  "obese", "phys_activity x obese")))
dfb_lab <- dfb_long |> group_by(coef) |> slice_max(abs(dfbetas), n = 3) |> ungroup()
p_dfb <- ggplot(dfb_long, aes(id, dfbetas)) +
  geom_hline(yintercept = c(-cut_dfb, cut_dfb), linetype = "dashed", colour = col_orange) +
  geom_point(size = 0.9, colour = col_blue, alpha = 0.6) +
  geom_text(data = dfb_lab, aes(label = id), size = 2.8, nudge_x = 12,
            colour = col_text) +
  facet_wrap(~ coef, ncol = 2) +
  labs(title = "DFBETAS by coefficient (Model 2)",
       subtitle = sprintf("Dashed lines: ±2/sqrt(n) = ±%.2f; labels = 3 largest per coefficient",
                          cut_dfb),
       x = "id", y = "DFBETAS")
save_fig(p_dfb, "diag_dfbetas", width = 8, height = 7)

# -----------------------------------------------------------------------------
# 7. Console report
# -----------------------------------------------------------------------------
show <- function(df) df |> mutate(across(where(is.numeric), ~ round(.x, 3))) |>
  print(width = Inf, n = Inf)
cat("\n== Box-Tidwell (Model 1 + x*ln(x)) ==\n"); show(tab_bt)
cat("\n== Runs test (independence, row order) ==\n"); show(tab_runs)
cat("\n== VIF ==\n"); show(tab_vif)
cat("\n== Hosmer-Lemeshow ==\n"); show(tab_hl)
cat("\n== Terms left out (added to Model 2) ==\n"); show(tab_left_out)
cat("\n== Influence: counts ==\n"); print(tab_counts)
cat("\n== Influential points (>= 2 criteria or |std resid| > 3) ==\n"); show(tab_infl)
cat("\nBinned residuals outside band:", sum(abs(binres$resid) > binres$band),
    "of", nrow(binres), "\n")
