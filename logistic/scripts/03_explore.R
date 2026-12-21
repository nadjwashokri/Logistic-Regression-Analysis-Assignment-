# =============================================================================
# 03_explore.R   (RREAAAPP: EXPLORE)
# -----------------------------------------------------------------------------
# Purpose : Describe the data with tables and plots, and FLAG anything
#           suspicious. Nothing is removed, recoded or transformed here.
# Inputs  : data/processed/depression_clean.rds
# Outputs : output/tables/explore_*.csv
#           output/figures/explore_*.png
# =============================================================================

source("scripts/00_setup.R")
dat <- load_clean()

# -----------------------------------------------------------------------------
# 1. Summary statistics
# -----------------------------------------------------------------------------
# Continuous: mean, SD, median, IQR (Q1-Q3), min, max
summ_cont <- function(df) {
  df |>
    summarise(across(
      c(years_working, phys_activity),
      list(
        n      = ~ sum(!is.na(.x)),
        mean   = ~ mean(.x),
        sd     = ~ sd(.x),
        median = ~ median(.x),
        q1     = ~ quantile(.x, 0.25),
        q3     = ~ quantile(.x, 0.75),
        iqr    = ~ IQR(.x),
        min    = ~ min(.x),
        max    = ~ max(.x)
      ),
      .names = "{.col}__{.fn}"
    )) |>
    pivot_longer(everything(), names_to = c("variable", "stat"), names_sep = "__") |>
    pivot_wider(names_from = stat, values_from = value) |>
    mutate(across(where(is.numeric), ~ round(.x, 2)))
}

tab_cont_overall <- summ_cont(dat) |> mutate(group = "Overall", .before = 1)

tab_cont_by_dep <- dat |>
  group_by(group = as.character(depression)) |>
  group_modify(~ summ_cont(.x)) |>
  ungroup()

tab_cont_by_obese <- dat |>
  group_by(group = as.character(obesity)) |>
  group_modify(~ summ_cont(.x)) |>
  ungroup()

tab_cont <- bind_rows(tab_cont_overall, tab_cont_by_dep, tab_cont_by_obese)
save_tab(tab_cont, "explore_continuous_summary")

# Categorical: frequencies and proportions
tab_cat <- dat |>
  select(obesity, depression) |>
  mutate(across(everything(), as.character)) |>
  pivot_longer(everything(), names_to = "variable", values_to = "level") |>
  count(variable, level) |>
  group_by(variable) |>
  mutate(pct = round(100 * n / sum(n), 1)) |>
  ungroup()
save_tab(tab_cat, "explore_categorical_freq")

# Cross-tabulation obesity x depression (row %), with chi-square test.
# Descriptive only: the crude association is estimated properly in 04_models.R
tab_cross <- dat |>
  count(obesity, depression) |>
  group_by(obesity) |>
  mutate(row_pct = round(100 * n / sum(n), 1)) |>
  ungroup()
save_tab(tab_cross, "explore_crosstab_obesity_depression")
chisq_od <- chisq.test(table(dat$obesity, dat$depression))

# Bivariate tests of the continuous variables by group (descriptive)
tab_bivar <- tribble(
  ~variable, ~by, ~test, ~p,
  "years_working", "depression", "Welch t",
  t.test(years_working ~ depression, data = dat)$p.value,
  "phys_activity", "depression", "Welch t",
  t.test(phys_activity ~ depression, data = dat)$p.value,
  "years_working", "obesity", "Welch t",
  t.test(years_working ~ obesity, data = dat)$p.value,
  "phys_activity", "obesity", "Welch t",
  t.test(phys_activity ~ obesity, data = dat)$p.value,
  "obesity", "depression", "Chi-square", chisq_od$p.value
) |>
  mutate(p = fmt_p(p))
save_tab(tab_bivar, "explore_bivariate_tests")

# -----------------------------------------------------------------------------
# 2. Correlation matrix (continuous variables; binary ones shown as 0/1 for
#    point-biserial r, for information)
# -----------------------------------------------------------------------------
cor_vars <- dat |>
  select(years_working, phys_activity, obese_num, depression_num)

cor_pearson  <- cor(cor_vars, method = "pearson")
cor_spearman <- cor(cor_vars, method = "spearman")

cor_long <- function(m, method) {
  as_tibble(m, rownames = "var1") |>
    pivot_longer(-var1, names_to = "var2", values_to = "r") |>
    mutate(method = method, r = round(r, 3))
}
tab_cor <- bind_rows(cor_long(cor_pearson, "pearson"),
                     cor_long(cor_spearman, "spearman"))
save_tab(tab_cor, "explore_correlations")

# p-value of the one continuous-continuous correlation
cor_test_yp <- cor.test(dat$years_working, dat$phys_activity)

# -----------------------------------------------------------------------------
# 3. Figures
# -----------------------------------------------------------------------------
# 3a. Histograms of continuous variables
p_hist_years <- ggplot(dat, aes(years_working)) +
  geom_histogram(binwidth = 2, boundary = 0, fill = col_blue, colour = "white",
                 linewidth = 0.5) +
  scale_x_continuous(limits = c(0, 40), breaks = seq(0, 40, 10)) +
  labs(title = "Years working", x = "Years", y = "Count")

p_hist_pa <- ggplot(dat, aes(phys_activity)) +
  geom_histogram(binwidth = 0.5, boundary = 0, fill = col_blue, colour = "white",
                 linewidth = 0.5) +
  scale_x_continuous(limits = c(0, 10), breaks = 0:10) +
  labs(title = "Physical activity score", x = "Score (0-10)", y = "Count")

save_fig(p_hist_years + p_hist_pa, "explore_histograms", width = 9, height = 3.8)

# 3b. Box plots of continuous variables by categorical variables (with points)
box_by <- function(x, group, pal, xlab, ylab) {
  ggplot(dat, aes({{ group }}, {{ x }}, colour = {{ group }})) +
    geom_boxplot(width = 0.45, outlier.shape = NA, linewidth = 0.5) +
    # seeded jitter: the figure is identical on every render
    geom_point(position = position_jitter(width = 0.15, height = 0, seed = 2026),
               alpha = 0.35, size = 1.2) +
    scale_colour_manual(values = pal, guide = "none") +
    labs(x = xlab, y = ylab)
}

p_box <- (box_by(years_working, depression, pal_depression, NULL, "Years working") +
            box_by(phys_activity, depression, pal_depression, NULL, "Physical activity")) /
  (box_by(years_working, obesity, pal_obesity, NULL, "Years working") +
     box_by(phys_activity, obesity, pal_obesity, NULL, "Physical activity")) +
  plot_annotation(title = "Continuous variables by depression (top) and obesity (bottom)")
save_fig(p_box, "explore_boxplots", width = 8, height = 7)

# 3c. Scatter plot between continuous variables, coloured by obesity
p_scatter <- ggplot(dat, aes(years_working, phys_activity, colour = obesity)) +
  geom_point(alpha = 0.6, size = 2) +
  geom_smooth(method = "lm", se = FALSE, linewidth = 0.8, formula = y ~ x) +
  scale_colour_manual(values = pal_obesity, name = NULL) +
  scale_x_continuous(limits = c(0, 40)) +
  scale_y_continuous(limits = c(0, 10), breaks = seq(0, 10, 2)) +
  labs(title = "Years working vs physical activity",
       subtitle = sprintf("Pearson r = %.2f (p = %s)", cor_test_yp$estimate,
                          fmt_p(cor_test_yp$p.value)),
       x = "Years working", y = "Physical activity score")
save_fig(p_scatter, "explore_scatter")

# 3d. Bar plots for categorical variables
bar_cat <- function(var, title) {
  dat |>
    count({{ var }}) |>
    mutate(pct = n / sum(n)) |>
    ggplot(aes({{ var }}, n)) +
    geom_col(width = 0.55, fill = col_blue) +
    geom_text(aes(label = sprintf("%d (%.1f%%)", n, 100 * pct)),
              vjust = -0.4, colour = col_text, size = 3.5) +
    scale_y_continuous(expand = expansion(mult = c(0, 0.12))) +
    labs(title = title, x = NULL, y = "Count")
}
# Proportion depressed within each obesity group
p_bar_cross <- dat |>
  count(obesity, depression) |>
  group_by(obesity) |>
  mutate(pct = n / sum(n)) |>
  ungroup() |>
  ggplot(aes(obesity, pct, fill = depression)) +
  geom_col(width = 0.55, colour = "white", linewidth = 0.6) +
  geom_text(aes(label = scales::percent(pct, accuracy = 0.1)),
            position = position_stack(vjust = 0.5), colour = "white", size = 3.5) +
  scale_fill_manual(values = pal_depression, name = NULL) +
  scale_y_continuous(labels = scales::percent) +
  labs(title = "Depression by obesity", x = NULL, y = "Percent within group")

save_fig(bar_cat(obesity, "Obesity") + bar_cat(depression, "Depression") + p_bar_cross,
         "explore_barplots", width = 11, height = 4)

# 3e. Correlation heat map (Pearson), diverging scale with neutral midpoint
p_cor <- cor_long(cor_pearson, "pearson") |>
  mutate(across(c(var1, var2), ~ factor(.x, levels = colnames(cor_vars))),
         r_fill = if_else(var1 == var2, NA_real_, r)) |>   # grey out diagonal
  ggplot(aes(var1, fct_rev(var2), fill = r_fill)) +
  geom_tile(colour = "white", linewidth = 1) +
  geom_text(aes(label = sprintf("%.2f", r)), colour = col_text, size = 3.6) +
  scale_fill_gradient2(low = col_blue, mid = "#f2f2f2", high = col_orange,
                       midpoint = 0, limits = c(-1, 1), name = "r",
                       na.value = "#f7f7f7") +
  labs(title = "Correlation matrix (Pearson)",
       subtitle = "obese_num and depression_num coded 0/1 (point-biserial r)",
       x = NULL, y = NULL) +
  theme(panel.grid = element_blank(), legend.position = "right")
save_fig(p_cor, "explore_correlation_matrix", width = 6.5, height = 5)

# 3f. Outcome against each continuous predictor: observed proportion depressed
#     within deciles (a first look at the shape of the relationship)
p_prop <- dat |>
  pivot_longer(c(years_working, phys_activity), names_to = "variable", values_to = "x") |>
  group_by(variable, obesity) |>
  mutate(bin = ntile(x, 5)) |>          # quintiles within each variable x group
  group_by(variable, obesity, bin) |>
  summarise(x = mean(x), prop = mean(depression_num), n = n(), .groups = "drop") |>
  ggplot(aes(x, prop, colour = obesity)) +
  geom_line(linewidth = 0.8) +
  geom_point(size = 2.4) +
  facet_wrap(~ variable, scales = "free_x",
             labeller = as_labeller(c(phys_activity = "Physical activity",
                                      years_working = "Years working"))) +
  scale_colour_manual(values = pal_obesity, name = NULL) +
  scale_y_continuous(labels = scales::percent, limits = c(0, 1)) +
  labs(title = "Proportion depressed across quintiles, by obesity",
       subtitle = "Quintiles formed within each obesity group (~57 not obese, ~23 obese per point)",
       x = "Mean value within quintile", y = "Proportion depressed")
save_fig(p_prop, "explore_proportion_depressed", width = 9, height = 4)

# -----------------------------------------------------------------------------
# 4. Flags (record only; no action taken here)
# -----------------------------------------------------------------------------
# Rules:
#  - values outside the allowed range or missing
#  - duplicated ids or duplicated full records
#  - univariate outliers: beyond 1.5*IQR from the quartiles (Tukey fences)
#  - values at the very edge of the scale (<= 1st or >= 99th percentile)
#  - "unexpected profile": depressed despite being in the lowest-risk corner
#    (PA >= 9, years <= 2) or not depressed despite the highest-risk corner
#    (obese, PA <= 1, years >= 35). Defined from the literature-based
#    hypotheses (Step 1), not from a fitted model.
tukey <- function(x) {
  q <- quantile(x, c(0.25, 0.75)); f <- 1.5 * IQR(x)
  x < q[1] - f | x > q[2] + f
}
edge <- function(x) x <= quantile(x, 0.01) | x >= quantile(x, 0.99)

flags <- dat |>
  mutate(
    dup_id           = duplicated(id) | duplicated(id, fromLast = TRUE),
    dup_record       = duplicated(select(dat, -id)) |
                       duplicated(select(dat, -id), fromLast = TRUE),
    out_of_range     = !between(years_working, 0, 40) | !between(phys_activity, 0, 10),
    tukey_years      = tukey(years_working),
    tukey_pa         = tukey(phys_activity),
    edge_years       = edge(years_working),
    edge_pa          = edge(phys_activity),
    unexpected_low_risk_depressed =
      depression == "depressed" & phys_activity >= 9 & years_working <= 2,
    unexpected_high_risk_not_depressed =
      depression == "not depressed" & obesity == "obese" &
      phys_activity <= 1 & years_working >= 35
  ) |>
  rowwise() |>
  mutate(n_flags = sum(c_across(dup_id:unexpected_high_risk_not_depressed))) |>
  ungroup() |>
  filter(n_flags > 0) |>
  arrange(desc(n_flags), id)

save_tab(flags, "explore_flags")

# Digit preference / heaping check: share of values ending in .0 or .5
heaping <- dat |>
  summarise(
    years_pct_whole_or_half = mean(round(years_working * 10) %% 5 == 0) * 100,
    pa_pct_whole_or_half    = mean(round(phys_activity * 10) %% 5 == 0) * 100
  )  # ~20% expected if the last digit is uniform

# -----------------------------------------------------------------------------
# 5. Console report
# -----------------------------------------------------------------------------
cat("\n== Continuous summary ==\n");            print(tab_cont, width = Inf)
cat("\n== Categorical frequencies ==\n");       print(tab_cat)
cat("\n== Obesity x depression (row %) ==\n");  print(tab_cross)
cat("\n== Bivariate tests ==\n");               print(tab_bivar)
cat("\n== Pearson correlations ==\n");          print(round(cor_pearson, 3))
cat("\n== Heaping (% ending .0/.5; ~20% expected) ==\n"); print(heaping)
cat("\n== Flagged rows (n =", nrow(flags), ") ==\n")
flag_cols <- flags |> select(where(is.logical)) |> select(where(any)) |> names()
print(select(flags, id, years_working, phys_activity, obesity, depression,
             all_of(flag_cols), n_flags), width = Inf)
