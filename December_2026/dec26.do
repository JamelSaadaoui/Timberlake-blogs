**# Monthly monetary surprises and real exchange rates | Timberlake
version 19.0
clear all
set more off
set type double
set scheme stcolor
graph set window fontface "Palatino Linotype"

global p 1
global H 24

**# 1. Monthly panel
use "Monetary_Surprises_Monthly.dta", clear

* Exclude Russia
drop if iso2 == "RU"
format month %tm
isid id month
xtset id month

* Increases in the BIS index denote real appreciation.
generate double ln_reer = 100 * ln(reer)
generate double d_reer = D.ln_reer
generate double mps10 = mps_bp / 10
label variable mps10 "Monetary surprise (10 basis points)"
label variable d_reer "Monthly real exchange rate change (%)"
* Panel starts and ends at each central bank's recorded coverage.
* Missing announcement values stay missing; no-event months are zero.

**# 2. Opening figure | Australia
global years 500 "2001" 552 "2006" 612 "2011" 672 "2016" 732 "2021"
global yearaxis xlabel($years, labsize(small) nogrid) ///
    xscale(range(500 755)) xtitle("")
global regions graphregion(color(white)) plotregion(color(white))

twoway spike mps_bp month if iso2 == "AU" & !missing(mps_bp), ///
    $yearaxis $regions ///
    title("A. Monetary policy surprises", size(medsmall)) ///
    ytitle("Basis points", size(small)) ylabel(, angle(horizontal)) ///
    lcolor(navy) lwidth(medthin) ///
    yline(0, lcolor(gs9) lpattern(dash)) name(MPS_AU, replace) nodraw

twoway line reer month if iso2 == "AU" & !missing(mps_bp), ///
    $yearaxis $regions ///
    title("B. Real effective exchange rate", size(medsmall)) ///
    ytitle("Index (2020 = 100)", size(small)) ylabel(, angle(horizontal)) ///
    lcolor(navy) lwidth(medthick) name(REER_AU, replace) nodraw

graph combine MPS_AU REER_AU, cols(1) xcommon imargin(small) ///
    title("Monetary surprises and the real exchange rate in Australia", ///
        size(medium)) ///
    note("Monthly data. Sources: Bolhuis, Das and Yao (2024); BIS.", ///
        size(vsmall)) ///
    graphregion(color(white)) xsize(8.5) ysize(6) ///
    name(Opening_Figure, replace)

graph export "Figure_01_Australia.pdf", replace
graph export "Figure_01_Australia.png", width(3200) replace

**# 3. Panel VAR and predictive tests
xtvar mps10 d_reer, lags($p) maxldep(1) fd onestep collapse

varstable

**# 4. Cumulative response from Stata
* Ordering lets the exchange rate respond within the month.
* Native COIRF: one standard deviation of the MPS innovation.
irf create policy, set("Monetary_Surprises", replace) ///
    step($H) order(mps10 d_reer)

irf table coirf, irf(policy) impulse(mps10) response(d_reer) level(90)

irf graph coirf, irf(policy) impulse(mps10) response(d_reer) ///
    level(90) lstep(0) ustep($H) xlabel(0(4)$H, nogrid) ///
    xscale(range(0 $H)) ylabel(#4, angle(horizontal) format(%5.2f) nogrid) ///
    xtitle("Months after the surprise") ///
    ytitle("Real exchange rate response (%)") ///
    byopts(title("Real exchange rate after a monetary surprise") ///
        legend(off) note("One-standard-deviation innovation; pointwise 90% CI.")) ///
    subtitle("") graphregion(color(white)) ///
    plot1opts(lcolor(navy) lwidth(medthick)) ///
    ci1opts(fcolor(blue%25) lcolor(blue%50) lwidth(vthin)) ///
    yline(0, lpattern(dash) lcolor(gs10) lwidth(thin)) ///
    xsize(8) ysize(4.8) name(Monetary_Surprises, replace)

graph export "Figure_Monetary_Surprises_REER.pdf", replace
graph export "Figure_Monetary_Surprises_REER.png", width(3200) replace

**# 5. Four-panel IRF matrix | rows are shocks, columns are responses
* The panel order is explicit, independent of variable-name sorting.
global style level(90) lstep(0) ustep(8) subtitle("") ///
    xlabel(0(2)8, labsize(small)) xscale(range(0 8)) xtitle("") ///
    ylabel(#4, angle(horizontal) format(%5.2f) labsize(small)) ///
    byopts(note("") legend(off)) graphregion(color(white)) ///
    plot1opts(lcolor(red) lwidth(medthick)) ///
    ci1opts(fcolor(blue%10) lcolor(blue%65) lwidth(vthin)) ///
    yline(0, lcolor(gs10) lpattern(dash)) nodraw

irf graph oirf, irf(policy) impulse(mps10) response(mps10) ///
    title("Monetary surprise (10 bp units)", size(medsmall)) ///
    ytitle("Shock: monetary surprise", size(small)) ///
    name(Policy_Policy, replace) $style

irf graph oirf, irf(policy) impulse(mps10) response(d_reer) ///
    title("Real exchange rate growth (%)", size(medsmall)) ///
    ytitle("") name(Policy_REER, replace) $style

irf graph oirf, irf(policy) impulse(d_reer) response(mps10) ///
    ytitle("Shock: exchange rate growth", size(small)) ///
    name(REER_Policy, replace) $style

irf graph oirf, irf(policy) impulse(d_reer) response(d_reer) ///
    ytitle("") name(REER_REER, replace) $style

graph combine Policy_Policy Policy_REER REER_Policy REER_REER, ///
    cols(2) xcommon imargin(1 2 1 2) graphregion(color(white)) ///
    title("Orthogonalized impulse responses", size(medium)) ///
    b1title("Months after the innovation", size(small)) ///
    note("{bf:Red line}: response to a one-standard-deviation innovation." ///
         "{bf:Blue band}: pointwise 90% confidence interval.", size(vsmall)) ///
    xsize(8.6) ysize(6.8) name(Four_Panel_OIRF, replace)

graph export "Figure_02_Four_Panel_OIRF.pdf", replace
graph export "Figure_02_Four_Panel_OIRF.png", width(3200) replace

