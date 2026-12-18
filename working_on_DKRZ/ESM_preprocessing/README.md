Author: Leonie Röntgen
Contact: leonie.rontgen@nbi.ku.dk
Date: Dec, 2026

The scripts in this directory have been used to pre-process TIPMIP-ESM output including:
    - selecting the experiments (piControl, up2p0, up2p0_gwl2p0, up2p0_gwl4p0)
    - selecting relevant variables (thetao, so, tas, pr) 
    - reducing the ESM output to the polar regions (SO or NO)
    - extracting ocean data on relevant depth (avg over depth ranges or one specific depth)
    - remapping to polar stereographic projection 
    
All necessary steps can be started from routine.sh.
In there, one can set the required ESM, variable, polar region (and depth level for the ocean).

The ESM EC-Earth3-ESM requires pre-processing with mergetime_ECearth.sh before 
running routine.sh.