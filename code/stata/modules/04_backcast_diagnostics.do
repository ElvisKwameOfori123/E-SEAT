/* E-SEAT R1 module: 04_backcast_diagnostics.do
   Reconstructed from the frozen successful Revision 1 Stata command log.
   Called by FINAL_ECOLEC_R1_MASTER.do; do not run standalone unless globals are set. */

/*******************************************************************************
* PART 8. 2022 BACKCASTING AND REFERENCE-THRESHOLD SENSITIVITY
*******************************************************************************/

use "$interdir/scenario_county_outputs.dta", clear

gen corn_share_reference = $corn_share_reference
label var corn_share_reference "Corn-share reference threshold, percent"

gen already_target = corn_share <= corn_share_reference if backcast_eligible == 1 & !missing(corn_share)
gen needs_change = corn_share > corn_share_reference if backcast_eligible == 1 & !missing(corn_share)

gen demand_channel_ok = me_corn_ethanol > $eps_sensitivity if backcast_eligible == 1 & !missing(me_corn_ethanol)
gen nearzero_sensitivity = abs(me_corn_ethanol) <= $eps_sensitivity if backcast_eligible == 1 & !missing(me_corn_ethanol)
gen nonpositive_sensitivity = me_corn_ethanol <= $eps_sensitivity if backcast_eligible == 1 & !missing(me_corn_ethanol)

gen target_change_corn = corn_share_reference - corn_share if needs_change == 1
label var target_change_corn "Required corn-share change to meet target, pp"

gen archive_required_dE = target_change_corn / me_corn_ethanol if needs_change == 1 & demand_channel_ok == 1
* [C8] RETAINED FOR THE ARCHIVE ONLY. Not published in any table or figure.
*      This quantity divides a county's gap by a sensitivity that captures the
*      differential component alone, so it routinely exceeds the observed 35.33
*      pp ethanol share. That extrapolation is what produced the >160 pp tail
*      Reviewer 2 queried. Reported nowhere in the revised manuscript.
label var archive_required_dE "ARCHIVE ONLY: gap divided by differential sensitivity, pp"

summarize ethanol_share_production if backcast_eligible == 1, meanonly
scalar E2022_backcast = r(mean)
scalar dE_decline25_back = -0.25 * E2022_backcast
scalar dE_decline50_back = -0.50 * E2022_backcast
scalar dE_fullremove_back = -1.00 * E2022_backcast

gen archive_required_pct_change = 100 * archive_required_dE / E2022_backcast
label var archive_required_pct_change "Required ethanol-share change relative to 2022, percent"

gen corn_under_decline25 = corn_share + me_corn_ethanol * dE_decline25_back
gen corn_under_decline50 = corn_share + me_corn_ethanol * dE_decline50_back
gen corn_under_fullremove = corn_share + me_corn_ethanol * dE_fullremove_back

replace corn_under_decline25 = 0 if corn_under_decline25 < 0 & !missing(corn_under_decline25)
replace corn_under_decline50 = 0 if corn_under_decline50 < 0 & !missing(corn_under_decline50)
replace corn_under_fullremove = 0 if corn_under_fullremove < 0 & !missing(corn_under_fullremove)

* [C4] The simulation removes the ESTIMATED DIFFERENTIAL component only. The
*      common national component is collinear with the year dummies and is not
*      identified, so it is not simulated. Naming corrected throughout.
label var corn_under_fullremove "Simulated corn share after complete differential-component removal, percent"

gen meet_25 = already_target == 1 | (needs_change == 1 & demand_channel_ok == 1 & corn_under_decline25 <= corn_share_reference)
gen meet_50 = already_target == 1 | (needs_change == 1 & demand_channel_ok == 1 & corn_under_decline50 <= corn_share_reference)
gen meet_full = already_target == 1 | (needs_change == 1 & demand_channel_ok == 1 & corn_under_fullremove <= corn_share_reference)
gen not_met_fullremove = needs_change == 1 & demand_channel_ok == 1 & corn_under_fullremove > corn_share_reference & !missing(corn_under_fullremove)
gen infeasible_full = needs_change == 1 & (demand_channel_ok == 0 | not_met_fullremove == 1)

capture drop backcast_class
gen backcast_class = .
replace backcast_class = 1 if already_target == 1
replace backcast_class = 2 if needs_change == 1 & demand_channel_ok == 1 & corn_under_decline25 <= corn_share_reference & !missing(corn_under_decline25)
replace backcast_class = 3 if needs_change == 1 & demand_channel_ok == 1 & corn_under_decline25 > corn_share_reference & corn_under_decline50 <= corn_share_reference & !missing(corn_under_decline50)
replace backcast_class = 4 if needs_change == 1 & demand_channel_ok == 1 & corn_under_decline50 > corn_share_reference & corn_under_fullremove <= corn_share_reference & !missing(corn_under_fullremove)
replace backcast_class = 5 if needs_change == 1 & demand_channel_ok == 1 & corn_under_fullremove > corn_share_reference & !missing(corn_under_fullremove)
replace backcast_class = 6 if needs_change == 1 & demand_channel_ok == 0

label define backcast_lbl ///
    1 "Already at or below threshold" ///
    2 "Crosses under 25% decline" ///
    3 "Crosses under 50% decline" ///
    4 "Crosses only after complete differential-component removal" ///
    5 "Remains above threshold" ///
    6 "Nonpositive sensitivity", replace
label values backcast_class backcast_lbl

tab backcast_class if backcast_eligible == 1, missing
quietly count if backcast_class == 6 & backcast_eligible == 1
assert r(N) == 0

capture drop transition_group
gen transition_group = .
replace transition_group = 1 if already_target == 1
replace transition_group = 2 if already_target != 1 & meet_full == 1 & infeasible_full != 1
replace transition_group = 3 if infeasible_full == 1

* [C4] Reviewer 1, terminology. "Already diversified" overstates what a corn
*      share measures; "demand-responsive" is misleading because estimated
*      sensitivities are near-identical across all three groups (see Part 8B).
*      The groups differ in starting position, not in responsiveness.
label define tg_lbl 1 "Already at or below threshold" 2 "Crosses under simulated removal" 3 "Residual specialization", replace
label values transition_group tg_lbl
label var transition_group "Three-group backcast classification"

save "$interdir/backcast_county_outputs_2022.dta", replace


/*******************************************************************************
* PART 8B. Q4 BACKCAST ARITHMETIC DIAGNOSTIC
*
* [C5] What does the backcast actually move, and how much of the classification
* is driven by the estimated differential response rather than by a county's
* 2022 starting position? These numbers belong in the revised Results because a
* reader can compute them from the published tables.
*******************************************************************************/

capture log close q4
log using "$qadir/qa_audit_Q4_backcast_arithmetic.txt", text replace name(q4)

di _n as result "--- Q4. WHAT COMPLETE DIFFERENTIAL-COMPONENT REMOVAL MOVES ---"

capture drop __adjust_pp __cutoff __gap_before __gap_after
gen double __adjust_pp = -me_corn_ethanol * dE_fullremove_back if backcast_eligible == 1
label var __adjust_pp "Simulated corn-share reduction under complete differential-component removal, pp"

di _n as text "Simulated adjustment, percentage points of corn share:"
summarize __adjust_pp if backcast_eligible == 1, detail

di _n as text "2022 corn share, for comparison:"
summarize corn_share if backcast_eligible == 1, detail

quietly summarize __adjust_pp if backcast_eligible == 1
local sd_adj = r(sd)
local mn_adj = r(mean)
quietly summarize corn_share if backcast_eligible == 1
local sd_corn = r(sd)
di _n as result "SD of simulated adjustment      = " %6.3f `sd_adj'
di as result "SD of 2022 corn share           = " %6.3f `sd_corn'
di as result "Ratio (adjustment / starting)   = " %6.3f `sd_adj'/`sd_corn'
di as result "Mean simulated adjustment, pp   = " %6.3f `mn_adj'

di _n as text "Implied classification cutoff. A county is classified as retaining"
di as text "residual specialization iff corn_share_2022 > threshold + adjustment."
gen double __cutoff = corn_share_reference + __adjust_pp if backcast_eligible == 1
summarize __cutoff if backcast_eligible == 1, detail

di _n as text "Correlation between starting position and estimated sensitivity:"
corr corn_share me_corn_ethanol if backcast_eligible == 1

di _n as text "Share of the gap that the estimated channel closes, among counties"
di as text "above the threshold in 2022:"
gen double __gap_before = corn_share - corn_share_reference if needs_change == 1
gen double __gap_after  = corn_under_fullremove - corn_share_reference if needs_change == 1
summarize __gap_before __gap_after if needs_change == 1
quietly summarize __gap_before if needs_change == 1
local gb = r(mean)
quietly summarize __gap_after if needs_change == 1
local ga = r(mean)
di as result "Mean gap before = " %6.2f `gb' "   after = " %6.2f `ga'
di as result "Share of gap closed = " %6.1f 100*(`gb'-`ga')/`gb' " percent"

di _n as text "Zero-floor censoring in Equation (A10). Group means reported in"
di as text "the appendix are censored means; report medians or footnote them."
count if backcast_eligible == 1 & corn_share + me_corn_ethanol * dE_fullremove_back < 0
di as result "Counties censored at zero under complete differential-component removal : " r(N)

capture drop __adjust_pp __cutoff __gap_before __gap_after

log close q4

di as result "Part 8B complete: Q4 diagnostic written to $qadir"

* Main backcast summary.
preserve
    keep if backcast_eligible == 1
    gen one = 1

    collapse (sum) n_counties=one n_already=already_target n_needs_change=needs_change ///
        n_demand_channel_ok=demand_channel_ok n_nonpositive=nonpositive_sensitivity ///
        n_meet_25=meet_25 n_meet_50=meet_50 n_meet_full=meet_full ///
        n_not_met=not_met_fullremove n_infeasible=infeasible_full

    foreach v in already needs_change demand_channel_ok nonpositive meet_25 meet_50 meet_full not_met infeasible {
        gen pct_`v' = 100 * n_`v' / n_counties
    }

    export excel using "$tabledir/table_14_backcast_summary_2022.xlsx", firstrow(variables) replace
restore

* [C8] REMOVED: table_15, the required-reduction percentile table.
* It is the same extrapolation as the old Figure 5 in numeric form. Its group
* mean of -148.96 pp is the most attackable number in the submitted paper and it
* is not reported in the revision. The underlying variable is retained in the
* archive but published nowhere.

* Threshold sensitivity.
tempname thandle
postfile `thandle' int target double n_counties n_already n_needs_change n_met25 n_met50 n_metfull n_notmet n_nonpos n_infeasible pct_already pct_infeasible ///
    using "$interdir/backcast_threshold_sensitivity.dta", replace

foreach T in 15 20 25 30 {
    capture drop __already __needs __ok __under25 __under50 __underfull __met25 __met50 __metfull __notmet __nonpos __infeasible

    gen byte __already = corn_share <= `T' if backcast_eligible == 1 & !missing(corn_share)
    gen byte __needs = corn_share > `T' if backcast_eligible == 1 & !missing(corn_share)
    gen byte __ok = me_corn_ethanol > $eps_sensitivity if backcast_eligible == 1 & !missing(me_corn_ethanol)
    gen double __under25 = corn_share + me_corn_ethanol * dE_decline25_back
    gen double __under50 = corn_share + me_corn_ethanol * dE_decline50_back
    gen double __underfull = corn_share + me_corn_ethanol * dE_fullremove_back

    replace __under25 = 0 if __under25 < 0 & !missing(__under25)
    replace __under50 = 0 if __under50 < 0 & !missing(__under50)
    replace __underfull = 0 if __underfull < 0 & !missing(__underfull)

    gen byte __met25 = __already == 1 | (__needs == 1 & __ok == 1 & __under25 <= `T')
    gen byte __met50 = __already == 1 | (__needs == 1 & __ok == 1 & __under50 <= `T')
    gen byte __metfull = __already == 1 | (__needs == 1 & __ok == 1 & __underfull <= `T')
    gen byte __notmet = __needs == 1 & __ok == 1 & __underfull > `T' & !missing(__underfull)
    gen byte __nonpos = __needs == 1 & __ok == 0
    gen byte __infeasible = __needs == 1 & (__notmet == 1 | __nonpos == 1)

    quietly count if backcast_eligible == 1
    local N = r(N)
    quietly count if __already == 1
    local A = r(N)
    quietly count if __needs == 1
    local Need = r(N)
    quietly count if __met25 == 1
    local M25 = r(N)
    quietly count if __met50 == 1
    local M50 = r(N)
    quietly count if __metfull == 1
    local MF = r(N)
    quietly count if __notmet == 1
    local NM = r(N)
    quietly count if __nonpos == 1
    local NP = r(N)
    quietly count if __infeasible == 1
    local INF = r(N)

    post `thandle' (`T') (`N') (`A') (`Need') (`M25') (`M50') (`MF') (`NM') (`NP') (`INF') (100*`A'/`N') (100*`INF'/`N')
}

postclose `thandle'

preserve
    use "$interdir/backcast_threshold_sensitivity.dta", clear
    export excel using "$tabledir/table_16_backcast_threshold_sensitivity.xlsx", firstrow(variables) replace
restore

export excel state_name_shp county_name_shp fips_code has_agdb_2022 backcast_eligible corn_share corn_share_reference target_change_corn ///
    me_corn_ethanol demand_channel_ok nearzero_sensitivity nonpositive_sensitivity ///
    corn_under_decline25 corn_under_decline50 corn_under_fullremove ///
    already_target needs_change meet_25 meet_50 meet_full not_met_fullremove infeasible_full backcast_class transition_group ///
    risk_index_100 scenario_adjustment_100 scenario_pressure_2030_100 ///
    using "$tabledir/table_17_backcast_counties_2022.xlsx", firstrow(variables) replace

preserve
    keep if backcast_eligible == 1
    collapse (mean) corn_share risk_index_100 scenario_adjustment_100 me_corn_ethanol corn_under_fullremove ///
        (sum) already_target needs_change demand_channel_ok nonpositive_sensitivity meet_25 meet_50 meet_full not_met_fullremove infeasible_full ///
        (count) n_counties=fips_code, by(state_name_shp)

    gen pct_infeasible = 100 * infeasible_full / n_counties
    export excel using "$tabledir/table_18_backcast_state_summary_2022.xlsx", firstrow(variables) replace
restore

di as result "Part 8 complete: corrected 2022 backcasting saved."
