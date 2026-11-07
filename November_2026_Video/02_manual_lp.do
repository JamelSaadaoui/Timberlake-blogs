**# AI coding for Stata: Level 2 - Manual local projections
* Jamel Saadaoui | Timberlake | November 2026
* Run from the folder containing this do-file and the data.

version 18.0
clear all
set more off

**# 1. Settings and data

global oil "brent"
global p 12
global H 49
global p_aug = $p + 1
global hmax = $H - 1

capture mkdir "output"
capture log close video2
log using "output/02_manual_lp.log", text replace name(video2)

use "November_GPR_Oil_Monthly.dta", clear
keep if inrange(month, tm(1985m1), tm(2026m6))
tsset month, monthly
generate double log_oil = 100 * ln_real_${oil}

**# 2. Build the same common sample as lpirf

* Require both outcomes at every horizon and all lagged controls.
* Keep the full time series so leads and lags remain available.
generate byte lp_sample = !missing(gpr_acts)

forvalues j = 1/$p_aug {
    quietly replace lp_sample = 0 ///
        if missing(L`j'.ln_world_ip, L`j'.log_oil)
}

forvalues h = 0/$hmax {
    quietly replace lp_sample = 0 ///
        if missing(F`h'.ln_world_ip, F`h'.log_oil)
}

count if lp_sample
preserve
keep month lp_sample
save "output/02_sample.dta", replace
restore

**# 3. Estimate one regression at each horizon

tempname results
tempfile estimates
postfile `results' int h double b se lb ub N ///
    using "`estimates'", replace

scalar z90 = invnormal(.95)

forvalues h = 0/$hmax {
    quietly regress F`h'.log_oil gpr_acts ///
        L(1/$p_aug).ln_world_ip L(1/$p_aug).log_oil ///
        if lp_sample, vce(robust)

    scalar bh = _b[gpr_acts]

    * regress reports HC1; remove its N/(N-k) adjustment.
    * This matches lpirf, vce(robust), without dfk.
    scalar seh = _se[gpr_acts] * sqrt(e(df_r) / e(N))
    scalar lo = scalar(bh) - scalar(z90) * scalar(seh)
    scalar hi = scalar(bh) + scalar(z90) * scalar(seh)

    * scalar() prevents lo from abbreviating the variable log_oil.
    post `results' (`h') (scalar(bh)) (scalar(seh)) ///
        (scalar(lo)) (scalar(hi)) (e(N))
}

postclose `results'
use "`estimates'", clear
sort h
assert _N == $H
assert !missing(b, se, lb, ub)
assert lb <= b & b <= ub
save "output/02_manual_lp.dta", replace
export delimited using "output/02_manual_lp.csv", replace

**# 4. Draw the response and pointwise confidence interval

twoway ///
    (rarea lb ub h, fcolor(blue%5) lcolor(blue)) ///
    (line b h, lcolor(red) lwidth(medthick)), ///
    xlabel(0(6)$hmax) ///
    xtitle("Months after the shock") ///
    ytitle("Real oil price response (%)") ///
    title("Real oil price response to a GPR act shock") ///
    subtitle("Pink Sheet series: ${oil}") ///
    note("Unit GPR innovation; pointwise 90% confidence interval.") ///
    legend(off) graphregion(color(white)) ///
    yline(0, lpattern(dash) lcolor(gs10)) ///
    xsize(5) name(GPR_oil_2, replace)

graph export "output/02_manual_lp.png", width(2000) replace
graph save "output/02_manual_lp.gph", replace

log close video2
