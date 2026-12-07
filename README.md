# E-SEAT

Code and data for the paper **Fuel-Market Reform and Structural Land-Use Lock-in in the U.S. Corn Belt**, published in *Ecological Economics* (2027), [doi:10.1016/j.ecolecon.2026.109294](https://doi.org/10.1016/j.ecolecon.2026.109294).

The study asks how county corn specialisation in 12 Midwest states responds when the national corn-ethanol demand signal weakens. It uses 1,048 counties across six Census of Agriculture waves (1997, 2002, 2007, 2012, 2017, 2022).

## Files

1. `code/stata/FINAL_ECOLEC_R1_MASTER.do`: master Stata script. Runs the analysis in order: data preparation, county panel, fixed-effects estimation, sensitivity, backcast, robustness checks and export of county results.
2. `code/stata/modules/`: the six analysis modules, run in order by the master script:
   - `01_prepare_panel.do`: builds the county panel. Suppressed Census values stay missing; they are not set to zero.
   - `02_main_event_exposure.do`: main fixed-effects regressions, event-style dynamics and the 2022 exposure index.
   - `03_robustness_scenarios.do`: robustness checks and the ethanol-demand scenarios.
   - `04_backcast_diagnostics.do`: the 2022 backcast and reference-point sensitivity.
   - `05_backcast_profiles.do`: backcast group profiles, residual corn-share gap and asymmetric reversibility.
   - `06_freeze_outputs.do`: freezes the county results, map values and Figure 5 data.
3. `code/python/FINAL_ECOLEC_R1_PUBLICATION_MAPS.py`: draws the paper's maps from the county results exported by Stata. It does not re-estimate anything.
4. `data/source/`: text copies of the smaller inputs (national corn and ethanol series, county corn indicators, ethanol plants, extensive-margin indicator).
5. `data/prepared/ohio_2022_corn_govpayment_prepared.csv`: 2022 Ohio county corn acreage and government payments, taken from the official USDA county tables.
6. `data/MANIFEST.csv`: file size and SHA-256 hash of every input, so you can check your local copies.
7. `data/verify_inputs.py`: checks your input files against `MANIFEST.csv`.
8. `data/README.md` and `documentation/DATA_PREPARATION.md`: where each input comes from and how it is prepared.
9. `RELEASE_CHECKLIST.md`: the release checks.

## How to run

1. Place the inputs listed in `data/MANIFEST.csv` in `data/local/` and run `python data/verify_inputs.py`.
2. Run `do code/stata/FINAL_ECOLEC_R1_MASTER.do` in Stata 18.5 or newer (StataNow) from the repository root. It ends by checking the published backcast classes (439 / 14 / 17 / 37 / 483).
3. Run `python code/python/FINAL_ECOLEC_R1_PUBLICATION_MAPS.py` to draw the maps.

Stata produces all estimates. Python only draws maps.

## Data

Sources: USDA Census of Agriculture, national corn and ethanol-use series, NCCPI soil productivity, county population, ethanol plant locations, and 2023 Census county boundaries. Part of the source material comes from the public [galvez-soriano/Papers/EthanolCorn](https://github.com/galvez-soriano/Papers/tree/main/EthanolCorn) repository (Le and Gálvez-Soriano), used with permission. Original datasets keep their providers' terms.

## Status

Complete replication code for the published article. All six modules were reconstructed from the Stata command log of the final Revision 1 run and rerun from the source inputs. The rerun reproduces the frozen R1 outputs:

- the backcast classes are exact (439 / 14 / 17 / 37 / 483);
- other values match to floating-point precision: the largest difference is 0.000006 on the 0-100 exposure index.

With current `reghdfe`, three coefficient-variance cells that the original run left empty (`v_bb`, `v_nn`, `v_bn`, and the prediction bounds built from them) are now filled in. The reported results do not use them.

## Citation and licence

Please cite the article:

> Ofori, E. K. (2027). Fuel-market reform and structural land-use lock-in in the U.S. Corn Belt. *Ecological Economics*, 253, 109294. https://doi.org/10.1016/j.ecolecon.2026.109294

The software: Ofori, E. K. (2026). E-SEAT: Ethanol Spatial Exposure and Agricultural Transition framework. GitHub's "Cite this repository" button and `CITATION.cff` give both. Acknowledgements are in `ACKNOWLEDGEMENTS.md`.

Code: GNU GPL v3.0. Source datasets keep their providers' terms.
