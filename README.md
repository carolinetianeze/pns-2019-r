# PNS 2019 — Chronic Non-Communicable Diseases Analysis

Analysis of the **2019 Brazilian National Health Survey (Pesquisa Nacional de Saúde — PNS)**, estimating the prevalence of chronic non-communicable diseases (NCDs) and their association with socioeconomic factors in the Brazilian adult population.

---

## Overview

This project uses complex survey design methods to produce nationally representative estimates of hypertension, diabetes, and obesity from PNS 2019 microdata. It also investigates socioeconomic gradients through stratified prevalences and a design-adjusted logistic regression model.

**Key questions addressed:**
- What is the prevalence of hypertension, diabetes, and obesity among Brazilian adults?
- How do these conditions vary by income, education, race/ethnicity, sex, and urban/rural area?
- Which socioeconomic factors remain independently associated with any NCD after adjustment?

---

## Data source

| Item | Detail |
|---|---|
| Survey | Pesquisa Nacional de Saúde (PNS) |
| Year | 2019 |
| Conducted by | IBGE (Brazilian Institute of Geography and Statistics) |
| Population | Non-institutionalised adults aged ≥ 18 years living in permanent private households |
| Sample size | ~280,000 individuals |
| Access | Public microdata via the [`PNSIBGE`](https://cran.r-project.org/package=PNSIBGE) R package |

---

## Repository structure

```
.
├── pns-2019.R   # Main analysis script
├── README.md                            # This file
├── fig1_overall_prevalences.png         # Bar chart — overall NCD prevalences
├── fig2_income_gradient.png             # Line chart — prevalence by income quintile
├── fig3_socioeconomic_factors.png       # Forest-style — education, race, area
├── fig4_forest_plot_or.png              # Forest plot — logistic regression ORs
├── tab1_overall_prevalences.csv         # Table — overall prevalences with 95% CI
└── tab2_stratified_prevalences.csv      # Table — stratified prevalences with 95% CI
```

---

## Methods

### Survey design
All estimates account for the complex sampling design of PNS 2019 (stratification, clustering, and survey weights) using the `survey` and `srvyr` R packages. Standard errors and confidence intervals are design-based.

### Outcomes
| Variable (dictionary code) | Definition |
|---|---|
| Hypertension (`Q00201`) | Self-reported medical diagnosis of hypertension — Q2a: 1=Yes, 2=No |
| Diabetes (`Q03001`) | Self-reported medical diagnosis of diabetes — Q30a: 1=Yes, 2=No |
| Obesity | BMI ≥ 30 kg/m² calculated as `P00104 / (P00404 / 100)²` (weight kg / height m²) |
| Any NCD | At least one of the three conditions above |

> **Note:** `P00104` = Final weight (kg); `P00404` = Final height (cm). There is no pre-computed BMI variable in the PNS 2019 raw microdata.

### Exposures
| Variable (dictionary code) | Categories |
|---|---|
| Income quintile | Derived from `VDF003` (continuous per capita household income, BRL) via `ntile()`. `VDFINQ` does not exist in the raw microdata. |
| Education (`VDD004A`) | 7 levels (1=No schooling … 7=Complete tertiary), collapsed to 4 groups |
| Race/Ethnicity (`C009`) | White (1) / Black or Mixed (2+4: Preta+Parda) / Other (3+5: Amarela+Indígena) |
| Sex (`C006`) | Male (1=Homem) / Female (2=Mulher) |
| Area (`V0026`) | Urban (1) / Rural (2) |
| Age group (`C008`) | 18–39 / 40–59 / 60+ years |

### Statistical model
Logistic regression fitted with `svyglm()` using a `quasibinomial` family to account for the complex design. Results are presented as odds ratios (OR) with 95% confidence intervals.

---

## Requirements

**R version:** ≥ 4.1.0

**Packages** (installed automatically by the script if missing):

```r
install.packages(c("PNSIBGE", "survey", "srvyr", "tidyverse", "gtsummary", "broom"))
```

| Package | Purpose |
|---|---|
| `PNSIBGE` | Downloads PNS microdata and survey design from IBGE API |
| `survey` | Complex survey design analysis |
| `srvyr` | Tidyverse-style wrapper for `survey` |
| `tidyverse` | Data wrangling and visualisation |
| `gtsummary` | Formatted regression tables |
| `broom` | Tidy model outputs |

---

## How to run

1. Clone the repository:
   ```bash
   git clone https://github.com/carolinetianeze/pns-2019-r
   cd pns-2019
   ```

2. Open R or RStudio and run:
   ```r
   source("pns-2019.R")
   ```

The script will download the microdata automatically on first run (~200 MB). An internet connection is required.

> **Note:** The first download may take a few minutes depending on your connection speed.

---

## Expected outputs

After running the script, the following files will be created in the working directory:

| File | Description |
|---|---|
| `fig1_overall_prevalences.png` | Bar chart showing prevalence (%) of each NCD with 95% CI |
| `fig2_income_gradient.png` | Prevalence of any NCD across income quintiles |
| `fig3_socioeconomic_factors.png` | Prevalence by education, race/ethnicity, and urban/rural area |
| `fig4_forest_plot_or.png` | Forest plot of adjusted odds ratios from logistic regression |
| `tab1_overall_prevalences.csv` | Numerical results for overall prevalences |
| `tab2_stratified_prevalences.csv` | Numerical results for all stratified analyses |

---

## Citation

If you use this code, please cite the original survey:

> IBGE — Instituto Brasileiro de Geografia e Estatística. **Pesquisa Nacional de Saúde 2019**: Atenção Primária à Saúde e Informações Antropométricas. Rio de Janeiro: IBGE, 2020. Available at: https://www.ibge.gov.br/pns2019

---
**Developed by Caroline** – *Pharmacoepidemiologist & RWE Analytics Consultant*