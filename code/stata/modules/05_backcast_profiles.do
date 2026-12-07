/* E-SEAT R1 module: 05_backcast_profiles.do
   Reconstructed from the frozen successful Revision 1 Stata command log.
   Called by FINAL_ECOLEC_R1_MASTER.do; do not run standalone unless globals are set. */

/*******************************************************************************
* PART 9. BACKCAST GROUP PROFILE, RESIDUAL GAP, AND ASYMMETRIC REVERSIBILITY
*******************************************************************************/

use "$interdir/backcast_county_outputs_2022.dta", clear

tab transition_group if backcast_eligible == 1, missing

* Backcast group profile. This table complements the county scatter by showing
* that starting specialization differs much more across groups than estimated
* ethanol-demand sensitivity.
capture drop simulated_reduction_pp
gen double simulated_reduction_pp = corn_share - corn_under_fullremove ///
    if backcast_eligible == 1 & !missing(corn_share, corn_under_fullremove)
label var simulated_reduction_pp ///
    "Simulated corn-share reduction after complete differential-component removal, pp"

preserve
    keep if backcast_eligible == 1

    collapse (count) n_counties=fips_code ///
        (mean) mean_corn_share=corn_share ///
        mean_corn_after_complete_removal=corn_under_fullremove ///
        mean_simulated_reduction_pp=simulated_reduction_pp ///
        mean_crop_intensity=crop_intensity ///
        mean_totalplant=totalplant ///
        share_ethanol_plant=ethanol_plant ///
        mean_nccpi=base_nccpi_1997 ///
        mean_risk_index=risk_index_100 ///
        mean_scenario_adjustment=scenario_adjustment_100 ///
        mean_ethanol_sensitivity=me_corn_ethanol ///
        mean_annual_return=AnnualReturn_2017 ///
        mean_land_value=LandValue, by(transition_group)

    gen share_ethanol_plant_pct = 100 * share_ethanol_plant

    order transition_group n_counties ///
        mean_corn_share mean_corn_after_complete_removal mean_simulated_reduction_pp ///
        mean_crop_intensity mean_nccpi share_ethanol_plant_pct ///
        mean_ethanol_sensitivity mean_land_value ///
        mean_totalplant mean_risk_index mean_scenario_adjustment mean_annual_return

    export excel using "$tabledir/table_19_backcast_group_profile_2022.xlsx", ///
        firstrow(variables) replace

    * Compact manuscript table supporting the Figure 5 county scatter.
    * We are already inside a preserve block, so do not call preserve again.
    keep transition_group n_counties mean_corn_share ///
        mean_corn_after_complete_removal mean_simulated_reduction_pp ///
        mean_ethanol_sensitivity mean_nccpi
    export excel using "$tabledir/table_19a_backcast_group_core_for_manuscript.xlsx", ///
        firstrow(variables) replace
restore

* State backcast-group composition.
preserve
    keep if backcast_eligible == 1

    contract state_name_shp transition_group
    bysort state_name_shp: egen state_total = total(_freq)
    gen pct_state = 100 * _freq / state_total

    export excel using "$tabledir/table_20_backcast_group_by_state_2022.xlsx", firstrow(variables) replace
restore

* Residual corn-share gap after complete differential-component removal.
capture drop residual_gap_pp residual_gap_class

gen residual_gap_pp = corn_under_fullremove - corn_share_reference if !missing(corn_under_fullremove)
replace residual_gap_pp = 0 if residual_gap_pp < 0 & !missing(residual_gap_pp)
label var residual_gap_pp "Residual corn-share gap after complete differential-component removal, pp"

gen residual_gap_class = .
replace residual_gap_class = 1 if residual_gap_pp == 0
replace residual_gap_class = 2 if residual_gap_pp > 0 & residual_gap_pp <= 5
replace residual_gap_class = 3 if residual_gap_pp > 5 & residual_gap_pp <= 15
replace residual_gap_class = 4 if residual_gap_pp > 15 & !missing(residual_gap_pp)

label define gap_lbl 1 "No residual gap" 2 "Small, 0-5 pp" 3 "Moderate, 5-15 pp" 4 "Large, >15 pp", replace
label values residual_gap_class gap_lbl
label var residual_gap_class "Residual corn-share gap class"

* Hard QA: no county with missing residual gap may receive a residual-gap class.
quietly count if missing(residual_gap_pp) & !missing(residual_gap_class)
assert r(N) == 0

tab residual_gap_class if backcast_eligible == 1, missing
summarize residual_gap_pp if transition_group == 3, detail

* Asset-value exposure associated with closing the residual gap.
preserve
    use "$interdir/analysis_panel_clean.dta", clear
    keep if Year == 2022 & !missing(log_land_value, corn_share, PopDen, statefp)

    * [C9] Q5. The submitted auxiliary regression omits NCCPI, which plausibly
    * drives both corn share and farmland value, so the gradient is largely soil
    * rent. Both versions are reported. DECISION RULE: if the corn-share
    * coefficient collapses once NCCPI is included, drop the screening measure
    * and its Table A7 column. If it survives, keep it and tighten the caveat.
    capture log close q5
    log using "$qadir/qa_audit_Q5_land_value_gradient.txt", text replace name(q5)

    di _n as result "--- Q5. LAND-VALUE GRADIENT, WITH AND WITHOUT NCCPI ---"

    di _n as text "As submitted (no NCCPI):"
    reg log_land_value corn_share i.statefp PopDen
    scalar beta_lv_corn = _b[corn_share]
    scalar se_lv_corn = _se[corn_share]
    estimates store lv_nonccpi

    di _n as text "With NCCPI added:"
    reg log_land_value corn_share nccpi i.statefp PopDen
    scalar beta_lv_corn_nccpi = _b[corn_share]
    scalar se_lv_corn_nccpi = _se[corn_share]
    estimates store lv_nccpi

    di _n as result "Corn-share gradient without NCCPI = " %9.6f beta_lv_corn
    di as result "Corn-share gradient with NCCPI    = " %9.6f beta_lv_corn_nccpi
    di as result "Proportion retained               = " %6.3f beta_lv_corn_nccpi/beta_lv_corn

    capture estout lv_nonccpi lv_nccpi using "$qadir/qa_Q5_land_value_gradient.txt", ///
        replace se keep(corn_share nccpi PopDen) ///
        mtitles("As submitted" "With NCCPI") ///
        title("Q5: land-value gradient sensitivity to soil quality")

    log close q5
restore

capture drop gap_lv_pct gap_lv_acre

* [C15] Use the NCCPI-adjusted descriptive gradient in the screening calculation.
gen gap_lv_pct = 100 * (exp(beta_lv_corn_nccpi * residual_gap_pp) - 1) if !missing(residual_gap_pp)
gen gap_lv_acre = LandValue * (exp(beta_lv_corn_nccpi * residual_gap_pp) - 1) if !missing(LandValue, residual_gap_pp)

label var gap_lv_pct  "Land-value exposure associated with residual gap, percent"
label var gap_lv_acre "Land-value exposure associated with residual gap, dollars per acre"

preserve
    keep if backcast_eligible == 1 & transition_group == 3
    gen one = 1

    collapse (sum) n_counties=one ///
        (mean) mean_gap_pp=residual_gap_pp mean_gap_lv_pct=gap_lv_pct mean_gap_lv_acre=gap_lv_acre ///
        (p50) median_gap_pp=residual_gap_pp ///
        (p75) p75_gap_pp=residual_gap_pp ///
        (p90) p90_gap_pp=residual_gap_pp ///
        (max) max_gap_pp=residual_gap_pp, by(residual_gap_class)

    export excel using "$tabledir/table_21_residual_corn_share_gap_summary.xlsx", firstrow(variables) replace
restore

export excel state_name_shp county_name_shp fips_code has_agdb_2022 backcast_eligible ///
    corn_share corn_under_fullremove corn_share_reference residual_gap_pp residual_gap_class ///
    gap_lv_pct gap_lv_acre transition_group risk_index_100 scenario_adjustment_100 scenario_pressure_2030_100 ///
    using "$tabledir/table_22_county_residual_corn_share_gap.xlsx", firstrow(variables) replace

* Asymmetric reversibility.
summarize ethanol_share_production if backcast_eligible == 1, meanonly
scalar E2022_asym = r(mean)
scalar dE_fullremove_asym = -1.00 * E2022_asym

tempname asymhandle
postfile `asymhandle' int reversibility_pct double n_counties n_residual pct_residual mean_corn_under_fullremove ///
    using "$interdir/backcast_asymmetric_reversibility.dta", replace

foreach lam in 100 75 50 25 {
    local L = `lam' / 100

    capture drop __corn_full __residual

    gen __corn_full = corn_share + (`L') * me_corn_ethanol * dE_fullremove_asym if backcast_eligible == 1 & !missing(corn_share, me_corn_ethanol)
    replace __corn_full = 0 if __corn_full < 0 & !missing(__corn_full)

    gen __residual = corn_share > $corn_share_reference & __corn_full > $corn_share_reference if backcast_eligible == 1 & !missing(__corn_full)

    quietly count if backcast_eligible == 1
    local N = r(N)

    quietly count if __residual == 1 & backcast_eligible == 1
    local LI = r(N)

    quietly summarize __corn_full if backcast_eligible == 1, meanonly
    local MeanCorn = r(mean)

    post `asymhandle' (`lam') (`N') (`LI') (100*`LI'/`N') (`MeanCorn')
}

postclose `asymhandle'

preserve
    use "$interdir/backcast_asymmetric_reversibility.dta", clear
    export excel using "$tabledir/table_23_asymmetric_reversibility.xlsx", firstrow(variables) replace
restore

save "$interdir/backcast_county_outputs_2022_with_groups_and_residual_gap.dta", replace
save "$outdir/final_county_outputs_for_maps_and_tables.dta", replace

di as result "Part 9 complete: backcast profiles, residual corn-share gap, asymmetric reversibility, and final dataset saved."
