/* E-SEAT R1 module: 02_main_event_exposure.do
   Reconstructed from the frozen successful Revision 1 Stata command log.
   Called by FINAL_ECOLEC_R1_MASTER.do; do not run standalone unless globals are set. */

/*******************************************************************************
* PART 3. MAIN TWFE REGRESSIONS AND COEFFICIENT STORAGE
*******************************************************************************/

use "$interdir/analysis_panel_clean.dta", clear

estimates clear

tempname coefhandle
postfile `coefhandle' ///
    str20 outcome_key str50 outcome_label ///
    double b_basecorn se_basecorn b_nccpi se_nccpi ///
    double v_bb v_nn v_bn N r2_a ///
    using "$interdir/clean_regression_coefficients_for_scenarios.dta", replace

local outcomes "corn_share crop_intensity log_land_value log_govpay_acre AnnualReturn_mi_final"
local keys     "corn crop land gov return"

forvalues k = 1/5 {
    local y   : word `k' of `outcomes'
    local key : word `k' of `keys'

    local ytitle ""
    if "`key'" == "corn"   local ytitle "Corn share"
    if "`key'" == "crop"   local ytitle "Crop intensity"
    if "`key'" == "land"   local ytitle "Log land value"
    if "`key'" == "gov"    local ytitle "Log government payment per acre"
    if "`key'" == "return" local ytitle "Annual return, millions"

    di as result "Running clean TWFE model: `ytitle'"

    reghdfe `y' c.basecorn_x_E c.nccpi_x_E c.PopDen ///
        if !missing(`y'), absorb(fips_code Year) vce(cluster fips_code)

    estimates store m_`key'
    estimates save "$sterdir/m_`key'.ster", replace

    matrix V = e(V)
    local ib = colnumb(V, "basecorn_x_E")
    local in = colnumb(V, "nccpi_x_E")

    post `coefhandle' ///
        ("`key'") ("`ytitle'") ///
        (_b[basecorn_x_E]) (_se[basecorn_x_E]) ///
        (_b[nccpi_x_E])    (_se[nccpi_x_E]) ///
        (V[`ib',`ib']) (V[`in',`in']) (V[`ib',`in']) ///
        (e(N)) (e(r2_a))
}

postclose `coefhandle'

esttab m_corn m_crop m_land m_gov m_return ///
    using "$tabledir/table_02_main_regressions_clean.rtf", ///
    replace se star(* 0.10 ** 0.05 *** 0.01) ///
    mtitles("Corn share" "Crop intensity" "Log land value" "Log gov pay" "Return") ///
    title("Ethanol-demand exposure and Midwest county outcomes: clean specification") ///
    label compress b(%9.5f) se(%9.5f) ///
    addnotes("County and year fixed effects absorbed using reghdfe." ///
             "Standard errors clustered at county level." ///
             "Main specification uses only predetermined 1997 corn share and NCCPI interactions." ///
             "Current plant variables are excluded from the main causal model.")

preserve
    use "$interdir/clean_regression_coefficients_for_scenarios.dta", clear
    export excel using "$tabledir/table_03_clean_coefficients_for_scenarios.xlsx", firstrow(variables) replace
restore

di as result "Part 3 complete: main regressions and coefficient storage saved."

/*******************************************************************************
* PART 4. EVENT-STYLE DYNAMICS
*******************************************************************************/

use "$interdir/analysis_panel_clean.dta", clear

capture drop z_basecorn z_basenccpi exposure_pc

egen z_basecorn = std(base_corn_share_1997)
egen z_basenccpi = std(base_nccpi_1997)

pca z_basecorn z_basenccpi
predict exposure_pc, score

* Orient score so higher values correspond to higher baseline corn specialization.
quietly corr exposure_pc base_corn_share_1997
if r(rho) < 0 replace exposure_pc = -exposure_pc

label var exposure_pc "Composite predetermined exposure score"

capture drop exp_2002 exp_2007 exp_2012 exp_2017 exp_2022

gen exp_2002 = exposure_pc * (Year == 2002)
gen exp_2007 = exposure_pc * (Year == 2007)
gen exp_2012 = exposure_pc * (Year == 2012)
gen exp_2017 = exposure_pc * (Year == 2017)
gen exp_2022 = exposure_pc * (Year == 2022)

reghdfe corn_share exp_2002 exp_2007 exp_2012 exp_2017 exp_2022 c.PopDen, ///
    absorb(fips_code Year) vce(cluster fips_code)

estimates store m_event

esttab m_event using "$tabledir/table_04_event_style_dynamics.rtf", ///
    replace se star(* 0.10 ** 0.05 *** 0.01) ///
    title("Event-style dynamics of predetermined exposure") ///
    label compress b(%9.4f) se(%9.4f) ///
    addnotes("1997 is the omitted base year." ///
             "Exposure is the first principal component of standardized 1997 corn share and 1997 NCCPI." ///
             "The sign is oriented so higher values correspond to higher 1997 corn specialization.")

preserve
    clear
    set obs 5
    gen year = .
    gen coefficient = .
    gen se = .
    gen ci_low = .
    gen ci_high = .

    local i = 1
    foreach yy in 2002 2007 2012 2017 2022 {
        replace year = `yy' in `i'
        replace coefficient = _b[exp_`yy'] in `i'
        replace se = _se[exp_`yy'] in `i'
        replace ci_low = coefficient - 1.96 * se in `i'
        replace ci_high = coefficient + 1.96 * se in `i'
        local ++i
    }

    export excel using "$tabledir/table_04_event_style_coefficients.xlsx", firstrow(variables) replace
restore

* Figure drawing is intentionally excluded from the analysis-only script.
* The event regression and table_04_event_style_coefficients.xlsx above are
* the frozen analytical inputs for the separate figures script.

di as result "Part 4 complete: event-style estimates and frozen coefficients saved."

/*******************************************************************************
* PART 5. DESCRIPTIVE 2022 EXPOSURE INDEX AND MAP DATA
*******************************************************************************/

use "$interdir/analysis_panel_clean.dta", clear

* 2017 annual return for group profiles.
preserve
    keep if Year == 2017
    keep fips_code AnnualReturn AnnualReturn_mi_final
    rename AnnualReturn AnnualReturn_2017
    rename AnnualReturn_mi_final AnnualReturn_mi_2017
    gen income_stress_2017 = -AnnualReturn_2017
    gen income_stress_mi_2017 = -AnnualReturn_mi_2017
    tempfile annual2017
    save `annual2017', replace
restore

keep if Year == 2022
isid fips_code

* [C14] Backcast eligibility is determined by the variables actually required
* for the 2022 starting position and the predetermined exposure gradient.
gen byte backcast_eligible = !missing(corn_share, base_corn_share_1997, base_nccpi_1997)
label var backcast_eligible "Eligible for corrected 2022 backcast"

quietly count if backcast_eligible == 1
di as result "Corrected 2022 backcast-eligible counties = " r(N)

replace totalplant = 0 if missing(totalplant)
replace ethanol_plant = 0 if missing(ethanol_plant)
replace ext_margin = 0 if missing(ext_margin)

capture drop z_corn z_crop z_ethanol z_plants z_ext z_nccpi

egen z_corn    = std(corn_share)
egen z_crop    = std(crop_intensity)
egen z_ethanol = std(ethanol_plant)
egen z_plants  = std(totalplant)
egen z_ext     = std(ext_margin)
egen z_nccpi   = std(base_nccpi_1997)

capture drop risk_raw risk_min risk_max risk_index_100
gen risk_raw = $w_corn*z_corn + $w_crop*z_crop + $w_ethanol*z_ethanol + $w_plants*z_plants + $w_ext*z_ext + $w_nccpi*z_nccpi

egen risk_min = min(risk_raw)
egen risk_max = max(risk_raw)
gen risk_index_100 = 100 * (risk_raw - risk_min) / (risk_max - risk_min)
label var risk_index_100 "Descriptive corn-ethanol exposure index, 0-100"

capture drop risk_raw_equal risk_equal_min risk_equal_max risk_index_equal_100
gen risk_raw_equal = (z_corn + z_crop + z_ethanol + z_plants + z_ext + z_nccpi) / 6
egen risk_equal_min = min(risk_raw_equal)
egen risk_equal_max = max(risk_raw_equal)
gen risk_index_equal_100 = 100 * (risk_raw_equal - risk_equal_min) / (risk_equal_max - risk_equal_min)
label var risk_index_equal_100 "Equal-weight exposure index, 0-100"

quietly corr risk_index_100 risk_index_equal_100
matrix C_equal = r(C)
scalar pearson_equal = C_equal[1,2]

quietly spearman risk_index_100 risk_index_equal_100
scalar spearman_equal = r(rho)

summarize risk_index_100, detail
scalar main_p90 = r(p90)

summarize risk_index_equal_100, detail
scalar equal_p90 = r(p90)

gen byte topdec_main  = risk_index_100 >= main_p90 if !missing(risk_index_100)
gen byte topdec_equal = risk_index_equal_100 >= equal_p90 if !missing(risk_index_equal_100)

count if topdec_main == 1
scalar n_topdec_main = r(N)

count if topdec_main == 1 & topdec_equal == 1
scalar n_topdec_overlap = r(N)
scalar pct_topdec_overlap = 100 * n_topdec_overlap / n_topdec_main

merge 1:1 fips_code using `annual2017'
tab _merge
drop _merge

save "$interdir/real_2022_county_exposure_data.dta", replace

preserve
    clear
    set obs 5
    gen str45 diagnostic = ""
    gen double value = .

    replace diagnostic = "Pearson correlation" in 1
    replace value = pearson_equal in 1

    replace diagnostic = "Spearman rank correlation" in 2
    replace value = spearman_equal in 2

    replace diagnostic = "Top-decile counties, main index" in 3
    replace value = n_topdec_main in 3

    replace diagnostic = "Top-decile overlap, counties" in 4
    replace value = n_topdec_overlap in 4

    replace diagnostic = "Top-decile overlap, percent" in 5
    replace value = pct_topdec_overlap in 5

    export excel using "$tabledir/table_A1_exposure_index_weight_robustness.xlsx", firstrow(variables) replace
restore

use "$cb_db", clear

* The new cartographic database and coordinate file share this _ID. Analytical
* values are merged by FIPS so the old TIGER _ID cannot contaminate the maps.
capture confirm numeric variable GEOID
if !_rc {
    gen long fips_code = GEOID
}
else {
    destring GEOID, gen(fips_code) force
}
replace fips_code = round(fips_code)
isid fips_code
count
assert r(N) == 1055

merge 1:1 fips_code using "$interdir/real_2022_county_exposure_data.dta"
tab _merge

quietly count if _merge == 3
assert r(N) == 1048
quietly count if _merge == 1
assert r(N) == 7
quietly count if _merge == 2
assert r(N) == 0

gen byte has_agdb_2022 = _merge == 3
label var has_agdb_2022 "County matched to AgDBase 2022"

replace backcast_eligible = 0 if has_agdb_2022 != 1 | missing(backcast_eligible)

* Preserve the manuscript/export variable names used later in the pipeline.
* For matched study counties these come directly from the analytical panel.
capture drop state_name_shp county_name_shp
gen str14 state_name_shp = State_str
gen str20 county_name_shp = County_str

drop _merge

count
local mapN = r(N)

count if has_agdb_2022 == 1
local matchedN = r(N)

count if backcast_eligible == 1
local eligibleN = r(N)

count if has_agdb_2022 == 0
local missingMapN = r(N)

di as result "Cartographic map data contain `mapN' counties, `matchedN' matched AgDBase counties,"
di as result "`eligibleN' corrected backcast-eligible counties, and `missingMapN' cartographic-only counties."

assert `mapN' == 1055
assert `matchedN' == 1048
assert `eligibleN' == 990
assert `missingMapN' == 7

save "$interdir/mapdata_2022_ranked.dta", replace

gsort -risk_index_100
export excel state_name_shp county_name_shp fips_code has_agdb_2022 backcast_eligible ///
    risk_index_100 risk_index_equal_100 corn_share crop_intensity base_nccpi_1997 ///
    ethanol_plant totalplant ext_margin AnnualReturn_2017 income_stress_2017 ///
    ethanol_share_production corn_price_bu ///
    using "$tabledir/table_01_baseline_top_exposure_2022.xlsx", firstrow(variables) replace

di as result "Part 5 complete: descriptive exposure index and map data saved."
