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
preserve
keep if iso2 == "AU" & !missing(mps_bp)

generate byte event_month = inlist(month, tm(2008m10), ///
    tm(2022m6), tm(2022m10))

global years 500 "2001" 552 "2006" 612 "2011" 672 "2016" 732 "2021"
global yearaxis xlabel($years, labsize(small) nogrid) ///
    xscale(range(500 755)) xtitle("")
global regions graphregion(color(white)) plotregion(color(white))
global grid lcolor(gs14) lpattern(solid) lwidth(vthin)

* Panel A. Monetary policy surprises
* RBA cash rate decisions:
* 7 Oct 2008: https://www.rba.gov.au/media-releases/2008/mr-08-20.html
* 7 Jun 2022: https://www.rba.gov.au/media-releases/2022/mr-22-14.html
* 4 Oct 2022: https://www.rba.gov.au/media-releases/2022/mr-22-33.html

twoway (spike mps_bp month, lcolor(navy) lwidth(medthin)) ///
    (scatter mps_bp month if event_month, ///
        msymbol(O) msize(small) mcolor(navy)), ///
    $yearaxis $regions legend(off) ///
    title("A. Monetary policy surprises", size(medsmall)) ///
    ytitle("Swap surprise (bp)", size(small)) ///
    ylabel(-100(50)50, angle(horizontal) labsize(small) nogrid) ///
    yline(-100 -50 50, $grid) ///
    yline(0, lcolor(gs9) lpattern(dash) lwidth(thin)) ///
    text(-79 589 "{bf:Oct 2008}  100 bp cash rate cut" ///
        "Swap surprise: -85 bp", placement(e) justification(left) ///
        size(small) color(gs3)) ///
    text(37 745 "{bf:Jun 2022}  50 bp cash rate hike" ///
        "Swap surprise: +36.4 bp", placement(w) justification(right) ///
        size(small) color(gs3)) ///
    text(-49 749 "{bf:Oct 2022}  25 bp cash rate hike" ///
        "Swap surprise: -48.4 bp", placement(w) justification(right) ///
        size(small) color(gs3)) ///
    name(MPS_AU, replace) nodraw

* Panel B. REER level and monthly changes at the three decisions
generate str40 reer_label = "{bf:" + string(month, "%tmMon_CCYY") + "} · " + ///
    cond(d_reer < 0, "−", "+") + ///
    strtrim(string(abs(d_reer), "%6.2f")) + "%" ///
    if event_month & !missing(d_reer)

* Keep the markers on the REER series and offset only the labels.
generate double label_y = reer if event_month
replace label_y = reer + 7 if month == tm(2022m6)
replace label_y = reer - 7 if month == tm(2022m10)

generate byte label_pos = 8 if month == tm(2008m10)
replace label_pos = 12 if month == tm(2022m6)
replace label_pos = 6  if month == tm(2022m10)

twoway (rspike reer label_y month if inlist(month, tm(2022m6), tm(2022m10)), ///
        lcolor(gs9) lwidth(vthin)) ///
    (line reer month, sort cmissing(n) lcolor(navy) lwidth(medthick)) ///
    (scatter reer month if event_month, msymbol(O) msize(small) ///
        mfcolor(white) mlcolor(navy) mlwidth(thin)) ///
    (scatter label_y month if event_month, msymbol(i) ///
        mlabel(reer_label) mlabvposition(label_pos) mlabgap(1.5) ///
        mlabsize(small) mlabcolor(gs3)), ///
    $yearaxis $regions legend(off) ///
    title("B. Real effective exchange rate", size(medsmall)) ///
    ytitle("Index (2020 = 100)", size(small)) ///
    ylabel(80(10)130, angle(horizontal) labsize(small) nogrid) ///
    yline(80 100 120, $grid) ///
    name(REER_AU, replace) nodraw

* Combine the two Australian panels and export Figure 1.
graph combine MPS_AU REER_AU, cols(1) xcommon imargin(small) ///
    title("Monetary surprises and the real exchange rate in Australia", ///
        size(medium)) ///
    note("Panel B labels show the monthly change in the real effective exchange rate." ///
         "Sources: Bolhuis, Das and Yao (2024), BIS and RBA decisions.", ///
         size(vsmall)) ///
    graphregion(color(white)) xsize(8.5) ysize(6) ///
    name(Opening_Figure, replace)

graph export "Figure_01_Australia.pdf", replace
graph export "Figure_01_Australia.png", width(3200) replace
restore

**# 3. Panel VAR and stability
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
