/* E-SEAT R1 module: 06_freeze_outputs.do
   Reconstructed from the frozen successful Revision 1 Stata command log.
   Called by FINAL_ECOLEC_R1_MASTER.do; do not run standalone unless globals are set. */

/*******************************************************************************
* PART 10. FREEZE ANALYTICAL OUTPUTS FOR FIGURES AND CARTOGRAPHY
*
* ANALYSIS ONLY. No graph or map is drawn in this file.
*******************************************************************************/

use "$outdir/final_county_outputs_for_maps_and_tables.dta", clear

* Final hard QA.
assert !missing(_ID)

quietly count if has_agdb_2022 == 1
assert r(N) == 1048

quietly count if backcast_eligible == 1
assert r(N) == 990

quietly count if backcast_eligible == 1 & backcast_class == 1
assert r(N) == 439

quietly count if backcast_eligible == 1 & inlist(backcast_class, 2, 3, 4)
assert r(N) == 68

quietly count if backcast_eligible == 1 & backcast_class == 5
assert r(N) == 483

quietly count if backcast_eligible == 1 & residual_gap_class == 1
assert r(N) == 507

quietly count if backcast_eligible == 1 & residual_gap_class == 2
assert r(N) == 97

quietly count if backcast_eligible == 1 & residual_gap_class == 3
assert r(N) == 168

quietly count if backcast_eligible == 1 & residual_gap_class == 4
assert r(N) == 218

quietly count if backcast_eligible == 0 & !missing(residual_gap_class)
assert r(N) == 0


* Frozen county values for publication maps.
preserve
    keep fips_code has_agdb_2022 backcast_eligible ///
         state_name_shp county_name_shp ///
         risk_index_100 scenario_adjustment_100 ///
         scenario_pressure_2030_100 ///
         backcast_class residual_gap_pp residual_gap_class

    sort fips_code
    export delimited using "$outdir/publication_map_values.csv", replace
    save "$outdir/publication_map_values.dta", replace
restore


* Frozen county values for the before/after scatter.
preserve
    keep if backcast_eligible == 1

    keep fips_code state_name_shp county_name_shp ///
         corn_share corn_under_fullremove ///
         corn_share_reference transition_group ///
         me_corn_ethanol simulated_reduction_pp

    sort fips_code
    export delimited using "$outdir/figure_05_before_after_values.csv", replace
    save "$outdir/figure_05_before_after_values.dta", replace
restore


* Submission-ready analytical tables only.
capture copy "$tabledir/table_02_main_regressions_clean.rtf" ///
    "$subdir/table_01_main_regressions_clean.rtf", replace

capture copy "$tabledir/table_04_event_style_dynamics.rtf" ///
    "$subdir/table_02_event_style_dynamics.rtf", replace

capture copy "$tabledir/table_11_scenario_assumptions.xlsx" ///
    "$subdir/table_03_scenario_assumptions.xlsx", replace

capture copy "$tabledir/table_13_scenario_state_summary.xlsx" ///
    "$subdir/table_04_scenario_state_summary.xlsx", replace

capture copy "$tabledir/table_14_backcast_summary_2022.xlsx" ///
    "$subdir/table_05_backcast_summary_2022.xlsx", replace

capture copy "$tabledir/table_16_backcast_threshold_sensitivity.xlsx" ///
    "$subdir/table_07_backcast_threshold_sensitivity.xlsx", replace

capture copy "$tabledir/table_18_backcast_state_summary_2022.xlsx" ///
    "$subdir/table_08_backcast_state_summary_2022.xlsx", replace

capture copy "$tabledir/table_19_backcast_group_profile_2022.xlsx" ///
    "$subdir/table_09_backcast_group_profile_2022.xlsx", replace

capture copy "$tabledir/table_19a_backcast_group_core_for_manuscript.xlsx" ///
    "$subdir/backcast_group_core_for_manuscript.xlsx", replace

capture copy "$tabledir/table_20_backcast_group_by_state_2022.xlsx" ///
    "$subdir/table_10_backcast_group_by_state_2022.xlsx", replace

capture copy "$tabledir/table_21_residual_corn_share_gap_summary.xlsx" ///
    "$subdir/table_11_residual_corn_share_gap_summary.xlsx", replace

capture copy "$tabledir/table_23_asymmetric_reversibility.xlsx" ///
    "$subdir/table_12_asymmetric_reversibility.xlsx", replace

capture copy "$tabledir/table_A1_exposure_index_weight_robustness.xlsx" ///
    "$subdir/table_A1_exposure_index_weight_robustness.xlsx", replace

capture copy "$tabledir/table_08_robustness_adding_current_plant_variables.rtf" ///
    "$subdir/table_A2_current_plant_robustness.rtf", replace

capture copy "$tabledir/table_09_state_clustered_sensitivity.rtf" ///
    "$subdir/table_A3_state_clustered_sensitivity.rtf", replace


di _n "============================================================"
di as result "E-SEAT R1 FULL ANALYSIS COMPLETE"
di as result "Finished: `c(current_date)' `c(current_time)'"
di as result "============================================================"
di as result "Output folder: $outdir"
di as result "Tables: $tabledir"
di as result "Frozen county dataset: $outdir/final_county_outputs_for_maps_and_tables.dta"
di as result "Frozen map values: $outdir/publication_map_values.csv"
di as result "Frozen Figure 5 data: $outdir/figure_05_before_after_values.csv"
di as result "No figures or maps are drawn by this analysis-only script."
