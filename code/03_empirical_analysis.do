version 17
clear all
set more off

/* Use the same project path as in 02_clean_data.do. */
global project_root "/ABSOLUTE/PATH/TO/financial-frictions-investment"
global processed     "$project_root/data_private/processed"
global results       "$project_root/results"

capture mkdir "$results"

foreach package in estout reghdfe xtabond2 asdoc {
    capture which `package'
    if _rc ssc install `package'
}

use "$processed/final.dta", clear
xtset gvkey year

/* Descriptive statistics and public figures. */
asdoc summarize empgrowth outputgrowth tfprgrowth operating_income_rate ///
    cashflow_rate, save("$results/summary.rtf") replace

foreach variable in empgrowth outputgrowth tfprgrowth ///
    operating_income_rate cashflow_rate {
    histogram `variable', percent name(hist_`variable', replace)
    graph export "$results/hist_`variable'.png", replace
}

/* Average Q and the continuous-panel restriction. */
gen double aveq = ((prcc_c * csho) + dt) / capital
label variable aveq "Average Q"

gen byte q_outlier = 0
_pctile aveq, nq(200)
replace q_outlier = 1 if aveq > r(r190) | aveq < r(r10)
bysort gvkey: egen byte firm_q_outlier = max(q_outlier)
drop if firm_q_outlier == 1
drop q_outlier firm_q_outlier

sort gvkey year
by gvkey: gen int run = cond(missing(L.aveq), 1, L.run + 1)
by gvkey: egen int maxrun = max(run)
drop if maxrun < 6

gen byte small_firm = emp < 75 if !missing(emp)
label variable small_firm "Employment below 75"

/* Remove firm-specific means for the variables used in the Euler equations. */
foreach variable in tfpr empgrowth irate outputgrowth tfprgrowth ///
    operating_income_rate cashflow_rate output_cap_r {
    quietly xtreg `variable', fe
    predict double `variable'_fe, e
    label variable `variable'_fe "`variable', firm effect removed"
}

gen double irate_fe_squared = irate_fe^2
gen double irate_squared = irate^2
gen double output_capital = output / capital

/* Pooled OLS benchmarks. */
eststo clear
eststo q_all: reg irate aveq cashflow_rate, vce(robust)
eststo q_size: reg irate aveq i.small_firm##c.cashflow_rate, vce(robust)
esttab q_all q_size using "$results/Qmodel_OLS.tex", replace ///
    stats(r2 N) wide title("Pooled OLS Q model")

eststo clear
eststo euler_pc: reg irate_fe L.irate_fe operating_income_rate ///
    L.irate_fe_squared small_firm, vce(robust)
eststo euler_ic: reg irate_fe L.irate_fe operating_income_rate ///
    L.irate_fe_squared output_capital small_firm, vce(robust)
esttab euler_pc euler_ic using "$results/Euler_OLS.tex", replace ///
    stats(r2 N) wide title("Pooled OLS Euler equations")

/* Difference GMM: full sample, larger firms, and smaller firms. */
eststo clear
foreach sample in all large small {
    local restriction ""
    if "`sample'" == "large" local restriction "if small_firm == 0"
    if "`sample'" == "small" local restriction "if small_firm == 1"

    eststo q_diff_`sample': xtabond2 irate aveq cashflow_rate i.year ///
        `restriction', gmm(aveq cashflow_rate, lag(2 4)) iv(i.year) ///
        noleveleq twostep robust small
}
esttab q_diff_all q_diff_large q_diff_small ///
    using "$results/Qmodel_diff.tex", replace stats(sarganp hansenp N) ///
    title("Difference GMM Q model")

eststo clear
foreach sample in all large small {
    local restriction ""
    if "`sample'" == "large" local restriction "if small_firm == 0"
    if "`sample'" == "small" local restriction "if small_firm == 1"

    eststo euler_diff_`sample': xtabond2 irate L.irate ///
        operating_income_rate L.irate_squared i.year `restriction', ///
        gmm(L.irate operating_income_rate L.irate_squared, lag(2 4)) ///
        iv(i.year) noleveleq twostep robust small
}
esttab euler_diff_all euler_diff_large euler_diff_small ///
    using "$results/Euler_diff.tex", replace stats(sarganp hansenp N) ///
    title("Difference GMM Euler equation")

/* System GMM. */
eststo clear
foreach sample in all large small {
    local restriction ""
    if "`sample'" == "large" local restriction "if small_firm == 0"
    if "`sample'" == "small" local restriction "if small_firm == 1"

    eststo q_system_`sample': xtabond2 irate aveq cashflow_rate i.year ///
        `restriction', gmm(aveq cashflow_rate, lag(2 4) collapse) ///
        iv(i.year) twostep robust small
}
esttab q_system_all q_system_large q_system_small ///
    using "$results/Qmodel_system.tex", replace stats(sarganp hansenp N) ///
    title("System GMM Q model")

eststo clear
foreach sample in all large small {
    local restriction ""
    if "`sample'" == "large" local restriction "if small_firm == 0"
    if "`sample'" == "small" local restriction "if small_firm == 1"

    eststo euler_system_`sample': xtabond2 irate L.irate ///
        operating_income_rate L.irate_squared i.year `restriction', ///
        gmm(L.irate operating_income_rate L.irate_squared, ///
            lag(2 4) collapse) iv(i.year) twostep robust small
}
esttab euler_system_all euler_system_large euler_system_small ///
    using "$results/Euler_system.tex", replace stats(sarganp hansenp N) ///
    title("System GMM Euler equation")

eststo clear
display as result "Tables and figures written to: $results"
