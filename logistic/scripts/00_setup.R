# =============================================================================
# 00_setup.R
# -----------------------------------------------------------------------------
# Purpose : Shared packages, plot theme, colours and helpers for scripts 02-06.
#           Sourced at the top of each analysis script; not run on its own.
# =============================================================================

suppressPackageStartupMessages({
  library(tidyverse)
  library(janitor)
  library(broom)
  library(patchwork)
})

# Output folders ---------------------------------------------------------------
dir_fig  <- "output/figures"
dir_tab  <- "output/tables"
dir_mod  <- "output/models"
walk(c(dir_fig, dir_tab, dir_mod, "data/processed"), dir.create,
     showWarnings = FALSE, recursive = TRUE)

# Colours ----------------------------------------------------------------------
# Two categorical slots from a colour-blind-validated palette (blue, orange),
# plus neutral greys. Each grouping variable keeps the same colours everywhere.
col_blue   <- "#257de0"
col_orange <- "#f47230"
col_grey   <- "#8c8c8c"
col_text   <- "#191919"

pal_obesity    <- c("not obese" = col_blue, "obese" = col_orange)
pal_depression <- c("not depressed" = col_blue, "depressed" = col_orange)

# Plot theme -------------------------------------------------------------------
theme_report <- function(base_size = 11) {
  theme_minimal(base_size = base_size) +
    theme(
      plot.title       = element_text(face = "bold", colour = col_text),
      plot.subtitle    = element_text(colour = "#666666"),
      axis.text        = element_text(colour = "#666666"),
      panel.grid.minor = element_blank(),
      panel.grid.major = element_line(colour = "#ebebeb", linewidth = 0.3),
      legend.position  = "top",
      legend.justification = "left",
      strip.text       = element_text(face = "bold")
    )
}
theme_set(theme_report())

# Helpers ----------------------------------------------------------------------
save_fig <- function(plot, name, width = 7, height = 4.5) {
  ggsave(file.path(dir_fig, paste0(name, ".png")), plot,
         width = width, height = height, dpi = 300, bg = "white")
}

save_tab <- function(df, name) {
  write_csv(df, file.path(dir_tab, paste0(name, ".csv")))
}

fmt_p <- function(p) if_else(p < 0.001, "<0.001", sprintf("%.3f", p))

# Read the cleaned data (created by 02_read_clean.R)
load_clean <- function() read_rds("data/processed/depression_clean.rds")
