**# AI coding for Stata: Level 3 - Mata
* Jamel Saadaoui | Timberlake | November 2026
* Run from the folder containing this file and the supplied data.
* Estimate the GPR acts dynamic multiplier with matrix operations.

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
capture log close mata_log
log using "output/03_mata.log", text replace name(mata_log)

use "November_GPR_Oil_Monthly.dta", clear
keep if inrange(month, tm(1985m1), tm(2026m6))
tsset month, monthly
generate double log_oil = 100 * ln_real_${oil}

**# 2. Build the design matrix and a common estimation sample

* Every horizon uses contemporaneous GPR and the same 13 lags.
* Future activity also enters sample selection, matching lpirf.
generate byte lp_sample = !missing(gpr_acts)
local xvars "gpr_acts"
local yvars ""

forvalues j = 1/$p_aug {
    generate double ip_l`j' = L`j'.ln_world_ip
    generate double oil_l`j' = L`j'.log_oil
    replace lp_sample = 0 if missing(ip_l`j', oil_l`j')
    local xvars "`xvars' ip_l`j' oil_l`j'"
}

forvalues h = 0/$hmax {
    if `h' == 0 {
        generate double oil_f`h' = log_oil
        generate double ip_f`h' = ln_world_ip
    }
    else {
        generate double oil_f`h' = F`h'.log_oil
        generate double ip_f`h' = F`h'.ln_world_ip
    }
    replace lp_sample = 0 if missing(oil_f`h', ip_f`h')
    local yvars "`yvars' oil_f`h'"
}

count if lp_sample
preserve
keep month lp_sample
save "output/03_sample.dta", replace
restore

**# 3. Estimate the coefficients and HC0 covariance in Mata

* X has N rows and 28 columns: GPR, 26 lags, and a constant.
* Y has N rows and 49 columns: oil outcomes at horizons 0--48.
* QR gives P = (X'X)^(-1)X' without forming the normal equations.
* B = P*Y estimates all horizons; each residual column gives HC0.

mata:
real matrix video_mata_lp()
{
    real matrix X, Y, P, B, U, V, results
    real scalar n, k, rankx, j, bh, seh, z

    X = st_data(., tokens(st_local("xvars")), "lp_sample")
    Y = st_data(., tokens(st_local("yvars")), "lp_sample")
    n = rows(X)
    X = X, J(n, 1, 1)
    k = cols(X)

    if (n <= k) {
        errprintf("Too few complete observations.\n")
        _error(2001)
    }

    P = qrsolve(X, I(n), rankx)
    if (rankx < k) {
        errprintf("The design matrix is not full rank.\n")
        _error(459)
    }

    B = P * Y
    U = Y - X * B
    z = invnormal(0.95)
    results = J(cols(Y), 6, .)

    for (j = 1; j <= cols(Y); j++) {
        // HC0: P * diag(u_h^2) * P', with no N/(N-k) factor.
        V = quadcross(P', U[, j]:^2, P')
        bh = B[1, j]
        seh = sqrt(V[1, 1])
        results[j, .] = (j-1, bh, seh, bh-z*seh, bh+z*seh, n)
    }

    return(results)
}

st_matrix("LP_result", video_mata_lp())
end

**# 4. Save the numerical results

matrix colnames LP_result = h b se lb ub N
clear
svmat double LP_result, names(col)
sort h
assert _N == $H
assert !missing(b, se, lb, ub)
label variable h "Months after the shock"
label variable b "Real oil price response (%)"
label variable se "HC0 standard error"
label variable lb "Lower pointwise 90% confidence limit"
label variable ub "Upper pointwise 90% confidence limit"
label variable N "Common estimation sample size"
save "output/03_mata.dta", replace
export delimited using "output/03_mata.csv", replace

**# 5. Oil-price response to a geopolitical-acts shock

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
    xsize(5) name(GPR_oil_3, replace)

graph export "output/03_mata.png", width(2000) replace
graph save "output/03_mata.gph", replace
log close mata_log
