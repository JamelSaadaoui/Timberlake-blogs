**# AI coding for Stata: Level 1 - lpirf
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
capture log close video1
log using "output/01_lpirf.log", text replace name(video1)

use "November_GPR_Oil_Monthly.dta", clear
keep if inrange(month, tm(1985m1), tm(2026m6))
tsset month, monthly
generate double log_oil = 100 * ln_real_${oil}

**# 2. Estimate local projections with the built-in command

* step(49) gives dynamic multipliers at horizons 0 through 48.
* No dfk or small: HC0 standard errors and normal critical values.
lpirf ln_world_ip log_oil, exog(gpr_acts) ///
    lags(1/$p_aug) step($H) vce(robust) level(90)

scalar lp_N = e(N)
generate byte lp_sample = e(sample)
preserve
keep month lp_sample
save "output/01_sample.dta", replace
restore

irf set "output/01_lpirf_${oil}.irf", replace
irf create gpr_oil

**# 3. Oil-price response to a geopolitical-acts shock

* dm denotes the response to an exogenous impulse in exog().
irf graph dm, irf(gpr_oil) impulse(gpr_acts) response(log_oil) ///
    level(90) lstep(0) ustep($hmax) xlabel(0(6)$hmax) ///
    ylabel(-.05(.05).20) yscale(range(-.05 .20)) ///
    xtitle("Months after the shock") ///
    ytitle("Real oil price response (%)") ///
    byopts(title("Real oil price response to a GPR act shock") ///
        subtitle("Pink Sheet series: ${oil}") ///
        note("Unit GPR innovation; pointwise 90% confidence interval.") ///
        legend(off)) ///
    graphregion(color(white)) name(GPR_oil_1, replace) ///
    plot1opts(lcolor(red) lwidth(medthick)) ///
    ci1opts(fcolor(blue%5) lcolor(blue)) ///
    yline(0, lpattern(dash) lcolor(gs10)) ///
    xsize(5) subtitle("")

graph export "output/01_lpirf.png", width(2000) replace
graph save "output/01_lpirf.gph", replace

**# 4. Save the plotted results for comparison

use "output/01_lpirf_${oil}.irf", clear
keep if irfname == "gpr_oil" & impulse == "gpr_acts" ///
    & response == "log_oil" & inrange(step, 0, $hmax)
keep step dm stddm
rename (step dm stddm) (h b se)
generate double lb = b - invnormal(.95) * se
generate double ub = b + invnormal(.95) * se
generate double N = scalar(lp_N)
order h b se lb ub N
sort h
assert _N == $H
assert !missing(b, se, lb, ub)
save "output/01_lpirf.dta", replace
export delimited using "output/01_lpirf.csv", replace

log close video1
