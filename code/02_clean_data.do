version 17
clear all
set more off

/* Set this to the absolute path of the public repository. */
global project_root "/ABSOLUTE/PATH/TO/financial-frictions-investment"
global raw           "$project_root/data_private/raw"
global processed     "$project_root/data_private/processed"
global results       "$project_root/results"

capture mkdir "$project_root/data_private"
capture mkdir "$raw"
capture mkdir "$processed"
capture mkdir "$results"

capture which winsor2
if _rc ssc install winsor2

/* --------------------------------------------------------------------------
   1. Prepare NBER-CES industry variables
   -------------------------------------------------------------------------- */

use "$raw/nberces_raw.dta", clear
compress
isid sic year
xtset sic year

gen double labor_ratio = pay / vadd
gen double labshare = (labor_ratio + L1.labor_ratio + L2.labor_ratio + ///
    L3.labor_ratio + L4.labor_ratio + L5.labor_ratio + L6.labor_ratio + ///
    L7.labor_ratio + L8.labor_ratio + L9.labor_ratio) / 10
drop labor_ratio
label variable labshare "Labor share in value added, 10-year moving average"

gen double capshare = 1 - labshare
label variable capshare "Capital share implied by the labor share"

gen double value_added_share = vadd / vship
gen double vaddfrac = (value_added_share + L1.value_added_share + ///
    L2.value_added_share + L3.value_added_share + L4.value_added_share + ///
    L5.value_added_share + L6.value_added_share + L7.value_added_share + ///
    L8.value_added_share + L9.value_added_share) / 10
drop value_added_share
label variable vaddfrac "Value added divided by shipments, 10-year moving average"

keep sic year labshare capshare vaddfrac piship piinv
compress
save "$processed/nberces.dta", replace

/* --------------------------------------------------------------------------
   2. Clean the licensed Compustat extract and merge industry variables
   -------------------------------------------------------------------------- */

use "$raw/compustat_raw.dta", clear

keep if fic == "USA"
keep if final == "Y"

capture confirm numeric variable gvkey
if _rc destring gvkey, replace
capture confirm numeric variable sic
if _rc destring sic, replace

drop if inrange(sic, 4900, 4999) | inrange(sic, 6000, 6999)

sort gvkey fyear
isid gvkey fyear, sort
xtset gvkey fyear

gen double acquisition_share = aqc / at
drop if acquisition_share > 0.05 & !missing(acquisition_share)
drop acquisition_share

/* Move net property, plant, and equipment forward one year. */
gen double beginning_ppent = L.ppent
drop ppent
rename beginning_ppent ppent
label variable ppent "Beginning-of-year net property, plant, and equipment"

drop if missing(at, ppent, emp, capxv, sale)
keep if at > 0 & ppent > 0 & emp > 0 & capxv > 0 & sale > 0

bysort gvkey: gen int firm_observations = _N
drop if firm_observations < 2
label variable firm_observations "Number of firm-year observations"

rename fyear year
merge m:1 year sic using "$processed/nberces.dta", keep(match) nogen
isid gvkey year, sort
xtset gvkey year
compress
save "$processed/mergedata.dta", replace

/* --------------------------------------------------------------------------
   3. Construct the analytical variables
   -------------------------------------------------------------------------- */

gen double investment = capxv / piinv
gen double capital = ppent / piinv
gen double irate = 100 * investment / capital

gen double outputva = (sale * vaddfrac) / piship
gen double outputgrowth = 100 * (outputva - L.outputva) / ///
    (0.5 * (outputva + L.outputva))
gen double empgrowth = 100 * (emp - L.emp) / (0.5 * (emp + L.emp))

gen double tfpr = ln(outputva) - capshare * ln(capital) - labshare * ln(emp)
gen double tfprgrowth = 100 * (tfpr - L.tfpr)

gen double operating_income_rate = oibdp / ppent
gen double cashflow_rate = (oibdp - intpn - txt + nopi + spi) / ppent
gen double output = (vaddfrac / piship) * sale
gen double output_cap_r = output / capital

drop if firm_observations < 5

foreach variable in empgrowth outputgrowth tfprgrowth ///
    operating_income_rate cashflow_rate {
    winsor2 `variable', replace cuts(5 95)
}

compress
save "$processed/final.dta", replace

display as result "Private analytical data written to: $processed/final.dta"
