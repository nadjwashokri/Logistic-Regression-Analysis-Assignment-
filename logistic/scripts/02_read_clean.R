# =============================================================================
# 02_read_clean.R   (RREAAAPP: READ)
# -----------------------------------------------------------------------------
# Purpose : Import the raw data, clean the column names, set variable types and
#           coding. Values are NOT changed (no recoding of suspicious values,
#           no exclusions) - that is decided later, in Assess.
# Inputs  : data/raw/depression_data.csv
# Outputs : data/processed/depression_clean.rds  (keeps factor coding)
#           data/processed/depression_clean.csv  (plain copy)
# =============================================================================

source("scripts/00_setup.R")

# 1. Import with explicit column types (fails loudly if the file changes) ------
raw <- read_csv(
  "data/raw/depression_data.csv",
  col_types = cols(
    id            = col_integer(),
    years_working = col_double(),
    phys_activity = col_double(),
    obesity       = col_character(),
    depression    = col_character()
  )
)

# 2. Clean column names (snake_case; no-op if already clean, but protects
#    against spaces/capitals if the file is ever re-exported) -----------------
raw <- raw |> clean_names()

# 3. Check the category labels are exactly the expected ones ------------------
stopifnot(
  setequal(unique(raw$obesity),    c("not obese", "obese")),
  setequal(unique(raw$depression), c("not depressed", "depressed"))
)

# 4. Coding ---------------------------------------------------------------------
# depression: factor with "not depressed" first, so glm() models P(depressed);
#             depression_num: 0 = not depressed, 1 = depressed (event)
# obesity   : factor with "not obese" as the reference level;
#             obese_num: 0 = not obese, 1 = obese
clean <- raw |>
  mutate(
    depression     = factor(depression, levels = c("not depressed", "depressed")),
    obesity        = factor(obesity,    levels = c("not obese", "obese")),
    depression_num = as.integer(depression == "depressed"),
    obese_num      = as.integer(obesity == "obese")
  )

# 5. Quick structure check -------------------------------------------------------
glimpse(clean)
cat("\nLevels (first = reference):\n")
print(map(select(clean, depression, obesity), levels))
cat("\nMissing values per column:\n")
print(colSums(is.na(clean)))

# 6. Save ---------------------------------------------------------------------
write_rds(clean, "data/processed/depression_clean.rds")
write_csv(clean, "data/processed/depression_clean.csv")
cat("\nSaved data/processed/depression_clean.rds (n =", nrow(clean), ")\n")
