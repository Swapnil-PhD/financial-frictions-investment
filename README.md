# Financial Frictions and Corporate Investment

This repository contains my notes, empirical analysis, and structural modeling of corporate investment under financial frictions. The empirical work studies whether investment is related to internal cash flow after accounting for investment opportunities. It uses average-Q investment equations and investment Euler equations estimated by pooled OLS, difference GMM, and system GMM. The structural section solves a dynamic investment model with stochastic productivity, capital-adjustment costs, and equity-issuance costs.

The compiled notes are available in [`Write up/financial_frictions_investment.pdf`](Write%20up/financial_frictions_investment.pdf). The corresponding LaTeX source and published figures are included.

## Repository contents

```text
README.md
LICENSE
Write up/
    financial_frictions_investment.tex
    financial_frictions_investment.pdf
code/
    01_download_compustat.sas
    02_clean_data.do
    03_empirical_analysis.do
    04_structural_model.m
    structural_model.m
figures/
    published figures
data/
    README.md
    simulated_data.csv
.gitignore
```

## Data availability

The firm-level data come from Compustat, accessed through Wharton Research Data Services (WRDS). Compustat is proprietary and is not included here. Researchers with their own authorized access can use `code/01_download_compustat.sas` to request the required fields and then run the Stata programs. The institutional subscription agreement and the current WRDS and S&P Global terms govern all use of those data.

The industry-level variables come from the NBER-CES Manufacturing Industry Database. That database is free to use with attribution, but its license restricts redistribution. Download the appropriate SIC version directly from the [NBER-CES data page](https://www.nber.org/research/data/nber-ces-manufacturing-industry-database). No original NBER-CES file is stored in this repository.

Neither the original inputs nor the cleaned and merged empirical datasets are included. The only file under `data/` is generated entirely by the structural model and contains no Compustat or NBER-CES observations.

## Reproducing the empirical analysis

The programs assume the following private local directories:

```text
data_private/raw/
data_private/processed/
results/
```

1. Run `code/01_download_compustat.sas` in the WRDS SAS environment. Save the resulting file as `data_private/raw/compustat_raw.dta` after downloading it to a secure location.
2. Download the NBER-CES SIC data from the official source and save the required Stata file as `data_private/raw/nberces_raw.dta`.
3. Open `code/02_clean_data.do`, set the `project_root` global to the repository's absolute path, and run the program. It creates private intermediate and final analytical files under `data_private/processed/`.
4. Run `code/03_empirical_analysis.do` to reproduce the descriptive figures and regression tables.

The Stata programs use `winsor2`, `estout`, `reghdfe`, `xtabond2`, and `asdoc`. The code installs missing community packages when needed.

## Structural model

MATLAB does not execute files whose names begin with a number. The requested `code/04_structural_model.m` is therefore an ordered index file, while `code/structural_model.m` contains the executable model. It solves the calibrated model by value-function iteration, calculates its stationary distribution, and simulates a time series using a fixed random-number seed. The simulation can be run without access to either licensed dataset. It writes `data/simulated_data.csv` and model figures to `figures/`.

The model-implied series are illustrative simulations, not observed firms. Empirical SMM target moments derived from Compustat are intentionally omitted. The preliminary parameter estimates reported in the notes are retained as results, but reproducing their estimation requires an authorized researcher to rebuild the target moments from the private analytical sample.

Run the model from the repository root in MATLAB:

```matlab
run('code/structural_model.m')
```

## Building the notes

From the repository root:

```bash
cd "Write up"
latexmk -pdf financial_frictions_investment.tex
```

## Citation and acknowledgement

When using the NBER-CES data, cite the version actually used. The current release is:

> Becker, Randy A., Wayne B. Gray, and Jordan Marvakov. (2021). “NBER-CES Manufacturing Industry Database (1958–2018, version 2021a).” National Bureau of Economic Research.

WRDS requests the following acknowledgement in research prepared using its services:

> Wharton Research Data Services (WRDS) was used in preparing this research. This service and the data available thereon constitute valuable intellectual property and trade secrets of WRDS and/or its third-party suppliers.

## License

The original code in this repository is released under the MIT License. The notes and original figures are provided under the Creative Commons Attribution 4.0 International license. No rights to Compustat, NBER-CES, or any other third-party data are granted.
