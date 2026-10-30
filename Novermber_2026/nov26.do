**# November blog: geopolitical risk and real oil prices.
**********************************************************************
* Stata 18 or later. Run with November_GPR_Oil_Monthly.dta in the
* project folder below. Outputs are written to its output subfolder.
* Baseline: Brent, exogenous geopolitical-acts impulse, lag augmentation.

version 18.0
clear all
set more off
set scheme stcolor

**# 1. Settings

* Set this to the folder containing the dataset and this do-file.
global project "C:\Users\jamel\Dropbox\Latex\PROJECTS\26-11-timberlake-blogs\november2026"

* Oil choices: brent, wti, dubai, oil_average.
* Change this one setting to estimate a different Pink Sheet price.
global oil "brent"

* Baseline lag order and number of projection steps.
global p 12
global H 49
global p_aug = $p + 1
* For dynamic multipliers, step(49) covers months 0 through 48.

cd "$project"
capture mkdir "output"
capture log close
log using "output/November_LPIRF_${oil}.log", text replace

**# 2. Load the monthly dataset

use "November_GPR_Oil_Monthly.dta", clear

* Common input-data span: the geopolitical-acts index ends in June 2026.
* Lags and future outcomes further shorten the estimation sample.
keep if inrange(month, tm(1985m1), tm(2026m6))
isid month
tsset month, monthly
assert !missing(gpr_acts, ln_world_ip, ln_real_${oil})

* Real prices were constructed as 100 * nominal oil price / US CPI.
* The dataset already carries CPI forward from the preceding month
* where requested; cpi_us_original and cpi_carried_forward record this.
* Multiplying log prices by 100 makes responses approximately percent.
generate double log_oil = 100 * ln_real_${oil}
label variable log_oil "Real oil price (100 x log)"

summarize gpr_acts ln_world_ip log_oil

**# 2b. Oil prices, geopolitical acts, and major episodes

twoway ///
    (tsline real_${oil}, yaxis(1) lcolor(red) lwidth(medthick)) ///
    (tsline gpr_acts, yaxis(2) lcolor(blue) lwidth(medium)), ///
    tline(1990m8 2001m9 2003m3 2022m2 2026m2, ///
        lcolor(gs10) lpattern(dash)) ///
    ttext(80 1990m8 "Kuwait invasion" ///
          80 2001m9 "9/11" ///
          80 2003m3 "Iraq war" ///
          80 2022m2 "Ukraine invasion" ///
          80 2026m2 "Iran war", ///
          orient(vertical) placement(w) size(small) color(gs6)) ///
    ytitle("Real oil price (1982–84 US$/barrel)", axis(1)) ///
    ytitle("Geopolitical acts (1985-2019 = 100)", axis(2)) ///
    ylabel(0(20)100, axis(1) angle(horizontal)) ///
    ylabel(0(200)1400, axis(2) angle(horizontal) nogrid) ///
    tlabel(1985m1(60)2025m1, format(%tmCCYY)) xtitle("") ///
    title("Oil prices and geopolitical acts") ///
    subtitle("Monthly data | Brent") ///
    legend(order(1 "Real oil price (left axis)" ///
                 2 "Geopolitical acts (right axis)") ///
                 rows(1) position(6)) ///
    graphregion(color(white)) scheme(stcolor) ///
    xsize(9) ysize(5) name(Oil_GPRA, replace)

graph export "output/November_Series_${oil}.png", width(3000) replace
graph export "output/November_Series_${oil}.svg", replace
graph save "output/November_Series_${oil}.gph", replace

**# 3. Short-run identification

/*
The identification is short-run recursive, with geopolitical acts
(GPRA, variable gpr_acts) ordered first. Conditional on the included
history, economic shocks do not affect GPRA within the month, while
activity and oil prices may respond immediately to the GPRA shock.

Let u_g be the GPRA innovation and u_x the economic innovations:

    u_g = p_gg * epsilon_g
    u_x = p_xg * epsilon_g + P_xx * epsilon_x,

with E(epsilon * epsilon') = I and p_gg > 0. The block p_xg is
unrestricted, allowing correlated reduced-form innovations.

For the same conditioning history, treating GPRA as contemporaneously
exogenous in the LP imposes the first-shock restriction of a Cholesky
identification with GPRA first. The ordering within the remaining
economic block does not affect this first identified shock.

Here, GPRA enters exog() and the controls are 13 lags of each outcome.
Stata reports its response as a dynamic multiplier (dm), scaled to a
one-index-point GPRA innovation. A Cholesky response to a one-standard-
deviation GPRA innovation uses the scale p_gg instead.
*/

**# 4. Lag-augmented local projections

* Use 12 baseline history lags plus one additional lag of each outcome.
* GPRA is the contemporaneous exogenous impulse. Use
* heteroskedasticity-robust standard errors and pointwise 90% intervals.

lpirf ln_world_ip log_oil, exog(gpr_acts) ///
    lags(1/$p_aug) step($H) vce(robust) level(90)

irf set "output/November_LPIRF_${oil}.irf", replace
irf create gpr_oil

**# 5. Oil-price response to a geopolitical-acts shock

* Stata calls an exogenous impulse's response a dynamic multiplier.
* Use dm for gpr_acts in exog(); irf and oirf refer to endogenous impulses.
irf graph dm, irf(gpr_oil) impulse(gpr_acts) response(log_oil) ///
    level(90) lstep(0) ustep($H) xlabel(0(6)$H) ///
    xtitle("Months after the shock") ///
    ytitle("Real oil price response (%)") ///
    byopts(title("Real oil price response to a GPR act shock") ///
        subtitle("Pink Sheet series: ${oil}") ///
        note("Unit GPR innovation; pointwise 90% confidence interval.") ///
        legend(off)) ///
    graphregion(color(white)) name(GPR_oil, replace) ///
    plot1opts(lcolor(red) lwidth(medthick)) ///
    ci1opts(fcolor(blue%5) lcolor(blue)) ///
    yline(0, lpattern(dash) lcolor(gs10)) ///
    xsize(5) subtitle("")

graph export "output/November_LPIRF_${oil}.svg", replace
graph export "output/November_LPIRF_${oil}.png", width(2400) replace
graph save "output/November_LPIRF_${oil}.gph", replace

* Write the numerical responses and confidence intervals to the log.
irf table dm, irf(gpr_oil) impulse(gpr_acts) response(log_oil) ///
    level(90) step($H)

log close

**# References for command syntax and inference
* https://www.stata.com/manuals/tslpirf.pdf
* https://www.stata.com/manuals/tslpirfpostestimation.pdf
* Montiel Olea and Plagborg-Moller (2021), Econometrica 89, 1789-1823.
**********************************************************************
