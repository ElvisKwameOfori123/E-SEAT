/* E-SEAT R1 module: 03_robustness_scenarios.do
   Reconstructed from the frozen successful Revision 1 Stata command log.
   Called by FINAL_ECOLEC_R1_MASTER.do; do not run standalone unless globals are set. */

/*******************************************************************************
* PART 6. ROBUSTNESS CHECKS
*******************************************************************************/

use "$interdir/analysis_panel_clean.dta", clear

* Baseline model for comparison.
reghdfe corn_share c.basecorn_x_E c.nccpi_x_E c.PopDen, absorb(fips_code Year) vce(cluster fips_code)
estimates store r_full

* Heterogeneity by baseline corn terciles.
xtile corn_tercile = base_corn_share_1997, nq(3)
label define cornterc 1 "Low baseline corn" 2 "Medium baseline corn" 3 "High baseline corn", replace
label values corn_tercile cornterc

reghdfe corn_share c.basecorn_x_E c.nccpi_x_E c.PopDen if corn_tercile == 1, absorb(fips_code Year) vce(cluster fips_code)
estimates store r_low

reghdfe corn_share c.basecorn_x_E c.nccpi_x_E c.PopDen if corn_tercile == 3, absorb(fips_code Year) vce(cluster fips_code)
estimates store r_high

esttab r_low r_full r_high using "$tabledir/table_05_heterogeneity_baseline_corn.rtf", ///
    replace se star(* 0.10 ** 0.05 *** 0.01) ///
    mtitles("Low baseline corn" "All counties" "High baseline corn") ///
    title("Heterogeneity by baseline corn specialization") label compress b(%9.4f) se(%9.4f)

* Exclude high baseline corn.
summarize base_corn_share_1997, detail
scalar basecorn_p90 = r(p90)
gen byte basecorn_top10 = base_corn_share_1997 >= basecorn_p90 if !missing(base_corn_share_1997)

reghdfe corn_share c.basecorn_x_E c.nccpi_x_E c.PopDen if basecorn_top10 != 1, absorb(fips_code Year) vce(cluster fips_code)
estimates store r_no_top10

esttab r_full r_no_top10 using "$tabledir/table_06_robustness_excluding_top10_corn.rtf", ///
    replace se star(* 0.10 ** 0.05 *** 0.01) ///
    mtitles("Full sample" "Excluding top 10% baseline corn") ///
    title("Robustness: excluding highest baseline corn counties") label compress b(%9.4f) se(%9.4f)

* Exclude high soil productivity.
summarize base_nccpi_1997, detail
scalar nccpi_p95 = r(p95)
gen byte high_nccpi = base_nccpi_1997 >= nccpi_p95 if !missing(base_nccpi_1997)

reghdfe corn_share c.basecorn_x_E c.nccpi_x_E c.PopDen if high_nccpi != 1, absorb(fips_code Year) vce(cluster fips_code)
estimates store r_no_highnccpi

esttab r_full r_no_highnccpi using "$tabledir/table_07_robustness_high_nccpi.rtf", ///
    replace se star(* 0.10 ** 0.05 *** 0.01) ///
    mtitles("Full sample" "Excluding top 5% NCCPI") ///
    title("Robustness: excluding highest-NCCPI counties") label compress b(%9.4f) se(%9.4f)

* Add current plant variables, explicitly robustness only.
reghdfe corn_share c.basecorn_x_E c.nccpi_x_E c.totalplant_x_E c.PopDen, absorb(fips_code Year) vce(cluster fips_code)
estimates store r_plus_plantcount

reghdfe corn_share c.basecorn_x_E c.nccpi_x_E c.plant_x_E c.PopDen, absorb(fips_code Year) vce(cluster fips_code)
estimates store r_plus_plantpresence

esttab r_full r_plus_plantcount r_plus_plantpresence using "$tabledir/table_08_robustness_adding_current_plant_variables.rtf", ///
    replace se star(* 0.10 ** 0.05 *** 0.01) ///
    mtitles("Clean" "Add plant count" "Add plant presence") ///
    title("Robustness: adding current plant infrastructure") ///
    label compress b(%9.4f) se(%9.4f) ///
    addnotes("Current plant variables are cross-sectional and excluded from the main causal model.")

* State-clustered standard errors.
reghdfe corn_share c.basecorn_x_E c.nccpi_x_E c.PopDen, absorb(fips_code Year) vce(cluster statefp)
estimates store r_statecluster_corn

reghdfe crop_intensity c.basecorn_x_E c.nccpi_x_E c.PopDen, absorb(fips_code Year) vce(cluster statefp)
estimates store r_statecluster_crop

esttab r_full r_statecluster_corn r_statecluster_crop using "$tabledir/table_09_state_clustered_sensitivity.rtf", ///
    replace se star(* 0.10 ** 0.05 *** 0.01) ///
    mtitles("Corn, county SE" "Corn, state SE" "Crop, state SE") ///
    title("Sensitivity: standard errors clustered by state") ///
    label compress b(%9.4f) se(%9.4f) ///
    addnotes("Only 12 state clusters are available, so this is reported as a sensitivity check.")

* Leave-one-state-out.
tempname loohandle
postfile `loohandle' int omitted_statefp double b_basecorn se_basecorn b_nccpi se_nccpi N r2_a ///
    using "$interdir/leave_one_state_out_corn.dta", replace

levelsof statefp, local(statefips)

foreach st of local statefips {
    quietly reghdfe corn_share c.basecorn_x_E c.nccpi_x_E c.PopDen if statefp != `st', ///
        absorb(fips_code Year) vce(cluster fips_code)

    post `loohandle' (`st') (_b[basecorn_x_E]) (_se[basecorn_x_E]) (_b[nccpi_x_E]) (_se[nccpi_x_E]) (e(N)) (e(r2_a))
}

postclose `loohandle'

preserve
    use "$interdir/leave_one_state_out_corn.dta", clear
    export excel using "$tabledir/table_10_leave_one_state_out_corn.xlsx", firstrow(variables) replace
restore

di as result "Part 6 complete: robustness checks saved."

/*******************************************************************************
* PART 7. ETHANOL-DEMAND SCENARIO ANALYSIS
*******************************************************************************/

use "$interdir/mapdata_2022_ranked.dta", clear

* Bring coefficients from coefficient file into scalars.
preserve
    use "$interdir/clean_regression_coefficients_for_scenarios.dta", clear

    foreach key in corn crop land gov return {
        foreach p in b_basecorn b_nccpi v_bb v_nn v_bn {
            quietly summarize `p' if outcome_key == "`key'", meanonly
            scalar `p'_`key' = r(mean)
        }
    }
restore

capture drop me_corn_ethanol me_crop_ethanol me_land_ethanol me_gov_ethanol me_return_ethanol

gen me_corn_ethanol   = b_basecorn_corn   * base_corn_share_1997 + b_nccpi_corn   * base_nccpi_1997
gen me_crop_ethanol   = b_basecorn_crop   * base_corn_share_1997 + b_nccpi_crop   * base_nccpi_1997
gen me_land_ethanol   = b_basecorn_land   * base_corn_share_1997 + b_nccpi_land   * base_nccpi_1997
gen me_gov_ethanol    = b_basecorn_gov    * base_corn_share_1997 + b_nccpi_gov    * base_nccpi_1997
gen me_return_ethanol = b_basecorn_return * base_corn_share_1997 + b_nccpi_return * base_nccpi_1997

label var me_corn_ethanol "Marginal effect of ethanol share on corn share, clean model"

capture drop me_corn_sign
gen byte me_corn_sign = .
replace me_corn_sign = 1 if me_corn_ethanol > $eps_sensitivity & !missing(me_corn_ethanol)
replace me_corn_sign = 2 if me_corn_ethanol < -$eps_sensitivity & !missing(me_corn_ethanol)
replace me_corn_sign = 3 if abs(me_corn_ethanol) <= $eps_sensitivity & !missing(me_corn_ethanol)

label define me_sign 1 "Positive" 2 "Negative" 3 "Near-zero", replace
label values me_corn_sign me_sign

tab me_corn_sign if backcast_eligible == 1, missing
summarize me_corn_ethanol if backcast_eligible == 1, detail

quietly count if backcast_eligible == 1
di as result "Corrected backcast sample N = " r(N)

summarize ethanol_share_production if backcast_eligible == 1, meanonly
scalar E2022 = r(mean)

scalar dE_statusquo = 0
scalar dE_exp10 = 0.10 * E2022
scalar dE_exp20 = 0.20 * E2022
scalar dE_decline25 = -0.25 * E2022
scalar dE_decline50 = -0.50 * E2022

di as result "2022 national ethanol share of corn production = " E2022

foreach s in statusquo exp10 exp20 decline25 decline50 {
    local dE dE_`s'

    gen pred_corn_pp_`s' = me_corn_ethanol * `dE'
    gen var_corn_pp_`s' = (`dE'^2) * (base_corn_share_1997^2 * v_bb_corn + base_nccpi_1997^2 * v_nn_corn + 2 * base_corn_share_1997 * base_nccpi_1997 * v_bn_corn)
    replace var_corn_pp_`s' = 0 if var_corn_pp_`s' < 0 & !missing(var_corn_pp_`s')
    gen se_corn_pp_`s' = sqrt(var_corn_pp_`s')
    gen pred_corn_pp_lo_`s' = pred_corn_pp_`s' - 1.96 * se_corn_pp_`s'
    gen pred_corn_pp_hi_`s' = pred_corn_pp_`s' + 1.96 * se_corn_pp_`s'

    gen pred_crop_pp_`s' = me_crop_ethanol * `dE'
    gen pred_dlog_land_`s' = me_land_ethanol * `dE'
    gen pred_land_pct_`s' = 100 * (exp(pred_dlog_land_`s') - 1)
    gen pred_dlog_gov_`s' = me_gov_ethanol * `dE'
    gen pred_gov_pct_`s' = 100 * (exp(pred_dlog_gov_`s') - 1)
    gen pred_return_mi_`s' = me_return_ethanol * `dE'
}

* Scenario assumption table.
preserve
    clear
    set obs 5
    * [C7] Reviewer 2, Table 4. Scenarios are now named by the magnitude of the
*      change in the national ethanol-demand measure, not by a statutory
*      instrument. An increase in aggregate RFS obligations need not translate
*      one-for-one into conventional corn-ethanol demand, and the model assumes
*      nothing about SAF. Scalar and variable stubs renamed to match.
gen str40 scenario = ""
gen str80 scenario_note = ""
    gen double shock_relative_to_2022 = .
    gen double delta_ethanol_share_pp = .
    gen double implied_ethanol_share = .

    replace scenario = "Status quo" in 1
    replace shock_relative_to_2022 = 0 in 1
    replace delta_ethanol_share_pp = dE_statusquo in 1
    replace implied_ethanol_share = E2022 + delta_ethanol_share_pp in 1

    replace scenario = "Moderate ethanol-demand expansion" in 2
    replace shock_relative_to_2022 = 0.10 in 2
    replace delta_ethanol_share_pp = dE_exp10 in 2
    replace implied_ethanol_share = E2022 + delta_ethanol_share_pp in 2

    replace scenario = "Strong ethanol-demand expansion" in 3
    replace shock_relative_to_2022 = 0.20 in 3
    replace delta_ethanol_share_pp = dE_exp20 in 3
    replace implied_ethanol_share = E2022 + delta_ethanol_share_pp in 3

    replace scenario = "Managed ethanol-demand decline" in 4
    replace shock_relative_to_2022 = -0.25 in 4
    replace delta_ethanol_share_pp = dE_decline25 in 4
    replace implied_ethanol_share = E2022 + delta_ethanol_share_pp in 4

    replace scenario = "Accelerated ethanol-demand decline" in 5
    replace shock_relative_to_2022 = -0.50 in 5
    replace delta_ethanol_share_pp = dE_decline50 in 5
    replace implied_ethanol_share = E2022 + delta_ethanol_share_pp in 5

    replace scenario_note = "Stylized changes in the national corn-ethanol demand measure, not forecasts of specific statutory reforms."

export excel using "$tabledir/table_11_scenario_assumptions.xlsx", firstrow(variables) replace
restore

capture drop z_risk z_land_loss z_return_loss z_corn_adjust ///
    scenario_adjustment scenario_adjustment_100 ///
    scenario_pressure_2030 scenario_pressure_2030_100 scen_min scen_max

egen z_risk = std(risk_index_100)
egen z_land_loss = std(-pred_land_pct_decline25)
egen z_return_loss = std(-pred_return_mi_decline25)
egen z_corn_adjust = std(abs(pred_corn_pp_decline25))

gen scenario_adjustment = 0.50*z_risk + 0.20*z_land_loss + 0.20*z_return_loss + 0.10*z_corn_adjust

egen scen_min = min(scenario_adjustment)
egen scen_max = max(scenario_adjustment)
gen scenario_adjustment_100 = 100 * (scenario_adjustment - scen_min) / (scen_max - scen_min)
label var scenario_adjustment_100 "Scenario adjustment index, managed ethanol-demand decline, 0-100"

* Backward-compatible aliases only. New manuscript tables, figures and maps use
* scenario_adjustment_100. These aliases can be retired after the revision archive freezes.
clonevar scenario_pressure_2030 = scenario_adjustment
clonevar scenario_pressure_2030_100 = scenario_adjustment_100
label var scenario_pressure_2030_100 "LEGACY alias of scenario_adjustment_100"

drop z_risk z_land_loss z_return_loss z_corn_adjust scen_min scen_max

save "$interdir/scenario_county_outputs.dta", replace

gsort -scenario_adjustment_100

export excel state_name_shp county_name_shp fips_code has_agdb_2022 backcast_eligible risk_index_100 scenario_adjustment_100 scenario_pressure_2030_100 ///
    corn_share crop_intensity totalplant ethanol_plant base_nccpi_1997 base_corn_share_1997 ///
    me_corn_ethanol me_corn_sign pred_corn_pp_decline25 pred_corn_pp_lo_decline25 pred_corn_pp_hi_decline25 ///
    pred_land_pct_decline25 pred_return_mi_decline25 pred_corn_pp_decline50 pred_land_pct_decline50 ///
    pred_corn_pp_exp10 pred_land_pct_exp10 pred_corn_pp_exp20 pred_land_pct_exp20 ///
    using "$tabledir/table_12_scenario_county_results.xlsx", firstrow(variables) replace

preserve
    keep if backcast_eligible == 1
    collapse (mean) risk_index_100 scenario_adjustment_100 me_corn_ethanol ///
        pred_corn_pp_decline25 pred_land_pct_decline25 pred_return_mi_decline25 ///
        pred_corn_pp_decline50 pred_land_pct_decline50 pred_corn_pp_exp10 pred_land_pct_exp10 ///
        pred_corn_pp_exp20 pred_land_pct_exp20 ///
        (count) n_counties=fips_code, by(state_name_shp)

    export excel using "$tabledir/table_13_scenario_state_summary.xlsx", firstrow(variables) replace
restore

di as result "Part 7 complete: ethanol-demand scenario analysis saved."
