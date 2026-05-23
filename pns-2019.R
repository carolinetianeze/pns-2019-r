# ==== 0. Packages ====
pkgs <- c("PNSIBGE", "survey", "srvyr", "tidyverse", "gtsummary", "broom")
install_if_missing <- pkgs[!pkgs %in% installed.packages()[, "Package"]]
if (length(install_if_missing)) install.packages(install_if_missing)

library(PNSIBGE)    # direct access to PNS microdata via IBGE API
library(survey)     # complex survey design analysis
library(srvyr)      # tidyverse-style interface for survey
library(tidyverse)
library(gtsummary)  # formatted descriptive tables
library(broom)      # tidy() for model outputs

# Output directory — all figures and tables will be saved here
results_dir <- "Results"
if (!dir.exists(results_dir)) dir.create(results_dir)

# ==== 1. Data download and preparation ====
# Variables:
#
#   C006    — Sex (C6): factor "Homem" / "Mulher"
#   C008    — Age in years (numeric, 0–130)
#   C009    — Race/ethnicity (C9): factor "Branca","Preta","Amarela","Parda","Indígena"
#   V0026   — Urban/rural: factor "Urbano" / "Rural"
#   VDD004A — Highest education level: factor with 7 levels
#   VDF003  — Per capita household income (BRL, numeric continuous)
#   VDF004  — Per capita income band (factor, 7 categories)
#   Q00201  — Self-reported hypertension (Q2a): factor "Sim" / "Não"
#   Q03001  — Self-reported diabetes (Q30a):    factor "Sim" / "Não"
#   P00104  — Final weight (kg, numeric)  — used to compute BMI
#   P00404  — Final height (cm, numeric)  — used to compute BMI
#
# Note: get_pns(design = TRUE) returns a survey.design object.
#       Variables are already returned as labelled factors by PNSIBGE.
#       New variables must be added with update() from the survey package,
#       NOT with dplyr::mutate() — mutate() does not work on survey designs.

vars_of_interest <- c(
  "C006", "C008", "C009",
  "V0026", "VDD004A", "VDF003", "VDF004",
  "Q00201", "Q03001",
  "P00104", "P00404"
)

pns_raw <- get_pns(
  year   = 2019,
  vars   = vars_of_interest,
  design = TRUE   # returns a survey.design object with V00291 as calibrated weight
)

# Inspect the underlying data frame
glimpse(pns_raw$variables)

# ==== 2. Analytical variable creation ====
# IMPORTANT: dplyr::mutate() does not work on survey.design objects.
# Use survey::update() to add new variables while preserving the design.
# PNSIBGE returns variables as labelled factors, so we use the text labels
# directly ("Sim"/"Não", "Homem"/"Mulher", "Urbano"/"Rural", etc.).

pns_design <- update(pns_raw,
                     # Hypertension: Q00201 factor with levels "Sim" / "Não" / NA
                     hypertension = case_when(
                       Q00201 == "Sim" ~ 1L,
                       Q00201 == "Não" ~ 0L,
                       TRUE            ~ NA_integer_
                     ),
                     # Diabetes: Q03001 factor with levels "Sim" / "Não" / NA
                     diabetes = case_when(
                       Q03001 == "Sim" ~ 1L,
                       Q03001 == "Não" ~ 0L,
                       TRUE            ~ NA_integer_
                     ),
                     # BMI: P00104 = weight (kg), P00404 = height (cm) — both numeric
                     bmi = P00104 / (P00404 / 100) ^ 2,
                     
                     obesity = case_when(
                       P00104 / (P00404 / 100) ^ 2 >= 30 ~ 1L,
                       P00104 / (P00404 / 100) ^ 2 <  30 ~ 0L,
                       TRUE ~ NA_integer_
                     ),
                     # Any NCD: at least one condition present
                     any_ncd = case_when(
                       Q00201 == "Sim"                              ~ 1L,   # hypertension
                       Q03001 == "Sim"                              ~ 1L,   # diabetes
                       P00104 / (P00404 / 100) ^ 2 >= 30           ~ 1L,   # obesity
                       Q00201 == "Não" & Q03001 == "Não" &
                         P00104 / (P00404 / 100) ^ 2 < 30          ~ 0L,
                       TRUE                                         ~ NA_integer_
                     ),
                     # Sex: C006 factor with levels "Homem" / "Mulher"
                     sex = factor(
                       case_when(
                         C006 == "Homem"  ~ "Male",
                         C006 == "Mulher" ~ "Female",
                         TRUE             ~ NA_character_
                       ),
                       levels = c("Male", "Female")
                     ),
                     # Race/ethnicity: C009 factor — collapse Preta + Parda into Black/Mixed
                     race = factor(
                       case_when(
                         C009 == "Branca"   ~ "White",
                         C009 %in% c("Preta", "Parda") ~ "Black/Mixed",
                         C009 %in% c("Amarela", "Indígena") ~ "Other",
                         TRUE ~ NA_character_
                       ),
                       levels = c("White", "Black/Mixed", "Other")
                     ),
                     # Education: VDD004A — 7-level factor, collapsed to 4 groups
                     education = factor(
                       case_when(
                         VDD004A %in% c(
                           "Sem instrução",
                           "Fundamental incompleto ou equivalente"
                         ) ~ "No schooling / incomplete primary",
                         
                         VDD004A %in% c(
                           "Fundamental completo ou equivalente",
                           "Médio incompleto ou equivalente"
                         ) ~ "Complete primary / incomplete secondary",
                         
                         VDD004A %in% c(
                           "Médio completo ou equivalente",
                           "Superior incompleto ou equivalente"
                         ) ~ "Complete secondary / incomplete tertiary",
                         
                         VDD004A == "Superior completo"
                         ~ "Complete tertiary",
                         
                         TRUE ~ NA_character_
                       ),
                       levels = c(
                         "No schooling / incomplete primary",
                         "Complete primary / incomplete secondary",
                         "Complete secondary / incomplete tertiary",
                         "Complete tertiary"
                       )
                     ),
                     # Income quintile: derived from VDF003 (continuous per capita income, BRL)
                     income_quintile = factor(
                       ntile(VDF003, 5),
                       levels = 1:5,
                       labels = paste0("Q", 1:5)
                     ),
                     # Urban/rural: V0026 factor with levels "Urbano" / "Rural"
                     area = factor(
                       case_when(
                         V0026 == "Urbano" ~ "Urban",
                         V0026 == "Rural"  ~ "Rural",
                         TRUE              ~ NA_character_
                       ),
                       levels = c("Urban", "Rural")
                     ),
                     # Age group: C008 is numeric (age in years)
                     age_group = cut(
                       C008,
                       breaks = c(18, 39, 59, Inf),
                       labels = c("18-39", "40-59", "60+"),
                       right  = TRUE,
                       include.lowest = TRUE
                     )
)

# Restrict to adults aged 18+ using subset() — the correct way with survey designs
pns_design <- subset(pns_design, C008 >= 18)

# ==== 3. Crude prevalences with 95% CI (design-based) ====

# Convert to srvyr for tidyverse-compatible syntax
pns_svy <- as_survey_design(pns_design)

outcomes <- c("hypertension", "diabetes", "obesity", "any_ncd")

prev_overall <- map_dfr(outcomes, function(var) {
  pns_svy %>%
    filter(!is.na(.data[[var]])) %>%
    summarise(
      outcome    = var,
      prevalence = survey_mean(.data[[var]], vartype = "ci", na.rm = TRUE)
    )
}) %>%
  mutate(across(where(is.numeric), ~ round(. * 100, 1)))

print(prev_overall)

# ==== 4. Stratified prevalences by socioeconomic variables ====
stratify <- function(svy, outcome, group) {
  svy %>%
    filter(!is.na(.data[[outcome]]), !is.na(.data[[group]])) %>%
    group_by(.data[[group]]) %>%
    summarise(
      prev    = survey_mean(.data[[outcome]], vartype = "ci", na.rm = TRUE),
      .groups = "drop"
    ) %>%
    mutate(
      outcome  = outcome,
      variable = group,
      category = as.character(.data[[group]])
    ) %>%
    select(outcome, variable, category, prev, prev_low, prev_upp)
}

groups <- c("income_quintile", "education", "race", "sex", "age_group", "area")

prev_stratified <- map_dfr(
  groups,
  ~ stratify(pns_svy, "any_ncd", .x)
) %>%
  mutate(across(prev:prev_upp, ~ round(. * 100, 1))) %>%
  # Drop rows where the category is NA (includes factor NAs converted to "NA" string)
  filter(!is.na(category), category != "NA")

print(prev_stratified)

# ==== 5. Visualizations ====
pns_theme <- theme_minimal(base_size = 13) +
  theme(
    plot.title       = element_text(face = "bold"),
    panel.grid.minor = element_blank(),
    legend.position  = "bottom"
  )

# 5a. Overall prevalences
p_overall <- prev_overall %>%
  mutate(outcome = recode(outcome,
                          hypertension = "Hypertension",
                          diabetes     = "Diabetes",
                          obesity      = "Obesity",
                          any_ncd      = "Any NCD"
  )) %>%
  ggplot(aes(x = fct_reorder(outcome, prevalence), y = prevalence)) +
  geom_col(fill = "#2C7BB6", width = 0.6) +
  geom_errorbar(
    aes(ymin = prevalence_low, ymax = prevalence_upp),
    width = 0.2, color = "gray30"
  ) +
  geom_text(aes(label = paste0(prevalence, "%")),
            hjust = -0.3, size = 4) +
  coord_flip() +
  labs(
    title    = "Prevalence of chronic diseases — Brazil, PNS 2019",
    subtitle = "Adults aged >= 18 years; 95% CI",
    x = NULL, y = "Prevalence (%)"
  ) +
  ylim(0, max(prev_overall$prevalence_upp) * 1.15) +
  pns_theme

print(p_overall)
ggsave(file.path(results_dir, "fig1_overall_prevalences.png"), p_overall,
       width = 8, height = 4, dpi = 300)

# 5b. Socioeconomic gradient — income quintile
p_income <- prev_stratified %>%
  filter(variable == "income_quintile", !is.na(category), category != "NA") %>%
  ggplot(aes(x = category, y = prev)) +
  geom_line(aes(group = 1), color = "#D7191C", linewidth = 1) +
  geom_point(size = 4, color = "#D7191C") +
  geom_errorbar(aes(ymin = prev_low, ymax = prev_upp),
                width = 0.15, color = "gray40") +
  labs(
    title    = "Prevalence of any NCD by household income quintile",
    subtitle = "Q1 = lowest income, Q5 = highest income",
    x = "Per capita income quintile", y = "Prevalence (%)"
  ) +
  pns_theme

print(p_income)
ggsave(file.path(results_dir, "fig2_income_gradient.png"), p_income,
       width = 7, height = 5, dpi = 300)

# 5c. Education, race and area — forest-style
p_socio <- prev_stratified %>%
  filter(variable %in% c("education", "race", "area")) %>%
  mutate(
    variable = recode(variable,
                      education = "Education",
                      race      = "Race/Ethnicity",
                      area      = "Area"
    )
  ) %>%
  ggplot(aes(x = prev, y = category, color = variable)) +
  geom_point(size = 3) +
  geom_errorbarh(aes(xmin = prev_low, xmax = prev_upp), height = 0.3) +
  facet_wrap(~ variable, scales = "free_y", ncol = 1) +
  labs(
    title = "Prevalence of any NCD by socioeconomic factors",
    x = "Prevalence (%)", y = NULL
  ) +
  theme(legend.position = "none") +
  pns_theme

print(p_socio)
ggsave(file.path(results_dir, "fig3_socioeconomic_factors.png"), p_socio,
       width = 8, height = 7, dpi = 300)

# ==== 6. Logistic regression — odds ratios with 95% CI ====
#    Outcome: any_ncd
#    Predictors: income quintile, education, race, sex, area
#    Adjustment: age_group
#    Family: quasibinomial (robust to complex survey structure)
model <- svyglm(
  any_ncd ~ income_quintile + education + race + sex + area + age_group,
  design = pns_design,
  family = quasibinomial(link = "logit")
)

# Formatted OR table
tbl_model <- tbl_regression(
  model,
  exponentiate = TRUE,
  label = list(
    income_quintile ~ "Income quintile (VDF003-derived)",
    education       ~ "Education (VDD004A)",
    race            ~ "Race/Ethnicity (C009)",
    sex             ~ "Sex (C006)",
    area            ~ "Urban/Rural (V0026)",
    age_group       ~ "Age group (C008)"
  )
) %>%
  bold_p(t = 0.05) %>%
  bold_labels()

print(tbl_model)

# Forest plot of odds ratios
or_tbl <- tidy(model, exponentiate = TRUE, conf.int = TRUE) %>%
  filter(term != "(Intercept)") %>%
  mutate(
    significant = p.value < 0.05,
    term = str_replace_all(term, c(
      "income_quintile" = "Income: ",
      "education"       = "Educ.: ",
      "race"            = "Race: ",
      "sex"             = "Sex: ",
      "area"            = "Area: ",
      "age_group"       = "Age: "
    ))
  )

p_forest <- or_tbl %>%
  ggplot(aes(x = estimate, y = fct_reorder(term, estimate),
             color = significant)) +
  geom_vline(xintercept = 1, linetype = "dashed", color = "gray50") +
  geom_point(size = 3) +
  geom_errorbarh(aes(xmin = conf.low, xmax = conf.high), height = 0.3) +
  scale_color_manual(
    values = c("TRUE" = "#D7191C", "FALSE" = "gray60"),
    labels = c("TRUE" = "p < 0.05", "FALSE" = "p >= 0.05"),
    name   = NULL
  ) +
  labs(
    title    = "Odds ratios for any NCD",
    subtitle = "Logistic regression with complex survey design (PNS 2019)",
    x = "Odds Ratio (95% CI)", y = NULL
  ) +
  pns_theme

print(p_forest)
ggsave(file.path(results_dir, "fig4_forest_plot_or.png"), p_forest,
       width = 9, height = 6, dpi = 300)

# ==== 7. Export prevalence tables ====
write_csv(prev_overall,    file.path(results_dir, "tab1_overall_prevalences.csv"))
write_csv(prev_stratified, file.path(results_dir, "tab2_stratified_prevalences.csv"))