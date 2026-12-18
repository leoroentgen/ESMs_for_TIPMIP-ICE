#!/bin/bash
#SBATCH --job-name=postprocess_ESM
#SBATCH --partition=shared
#SBATCH --mem=1G
#SBATCH --time=00:30:00     		#previously for thetao 4:00:00
#SBATCH --output=pipeline_%j.out
#SBATCH --error=pipeline_%j.err

#-----------------------------------------------------------------------------
# Postprocessing pipeline for TIPMIP_ESMs
# This program starts the routine for preprocessing the data
# INPUT    global cmorized ESM output of one variable for whole timeseries and all vertical levels on their projection
# OUTPUT   Southern Ocean ESM output of one variable for whole timeseries and ONE vertical level on polar stereographic projection
#-----------------------------------------------------------------------------

set -euo pipefail
SHELL=/bin/bash


#-----------------
# User settings
#-----------------
MODEL="NORESM" #NORESM | GFDL | MIROC | ACCESS | EC | IPSL | GISS | UK (atm only)
VAR="tas" # tas | pr | thetao | so | siconc | mlotst
REGION="SO" #NO (northern ocean) or SO (southern ocean)


# ----------------
# Depth configuration
# ----------------
# DEPTH_MODE:
#   none   -> atmosphere / no vertical selection
#   single -> select one level
#   range  -> average over depth interval

DEPTH_MODE="none"

# single level (used only if DEPTH_MODE=single)
#DEPTH=565.29229736  
#DEPTH=508.63989258
DEPTH=411.79385376

# range (used only if DEPTH_MODE=range) 200-500 for Greenland (NO) and 400-550 for Antarctica (SO)
DEPTH_MIN=200
DEPTH_MAX=500


# -----------------
# Model-specific depth correction (only for single-level mode)
# -----------------
if [[ "$MODEL" == "GFDL" && "$DEPTH_MODE" == "single" ]]; then
    if [[ "$DEPTH" == "411.79385376" ]]; then
        DEPTH=446.936645507812
    elif [[ "$DEPTH" == "508.63989258" ]]; then
        DEPTH=524.170593261719
    elif [[ "$DEPTH" == "565.29229736" ]]; then
        DEPTH=617.736328125
    fi

elif [[ "$MODEL" == "NORESM" && "$DEPTH_MODE" == "single" ]]; then
    if [[ "$DEPTH" == "411.79385376" ]]; then
        DEPTH=450
    elif [[ "$DEPTH" == "508.63989258" ]]; then
        DEPTH=500
    elif [[ "$DEPTH" == "565.29229736" ]]; then
        DEPTH=550
    fi
fi


if [[ "$DEPTH_MODE" == "single" ]]; then
    DEPTH_TAG="level_${DEPTH}"

elif [[ "$DEPTH_MODE" == "range" ]]; then
    DEPTH_TAG="depth_${DEPTH_MIN}-${DEPTH_MAX}"

elif [[ "$DEPTH_MODE" == "none" ]]; then
    DEPTH_TAG="level_0"
    DEPTH=0
fi

#-----------
# Log
#----------
LOGFILE="/scratch/b/b383949/logs/pipeline_${MODEL}_${VAR}_${REGION}_${DEPTH_TAG}.log"
mkdir -p "$(dirname "$LOGFILE")"
export PIPELINE_LOG="$LOGFILE"

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" | tee -a "$PIPELINE_LOG"
}

log "RUN CONFIG: model=$MODEL var=$VAR region=$REGION mode=$DEPTH_MODE depth_tag=$DEPTH_TAG"

#These are the programs used to process the ESM data
#select_region_depth.sh		choosing only one depth of the ocean (or surface for atm) and only the southern ocean (SO) to reduce the file sizes
#remapping_script_level.sh	remapping the data (of the already selected files) to the polar stereographic projection
#get_mask_UKESM.sh		create a mask for the UKESM data which does not mask out the land area 
#clip_UKESM_data_cineca 	clips the UKESM data so the land area is set to NaN (according to the mask created with get_mask_UKESM.sh)

export SCRIPT_region_depth="/home/b/b383949/preprocessing_script/select_region_depth.sh"
export SCRIPT_CREATE_MASK="/work/bm1448/analysis/lroentgen/get_mask_UKESM.sh"
export SCRIPT_CLIP2_MASK="/home/b/b383949/preprocessing_script/clip_UKESM_data.sh"
export SCRIPT_remap="/home/b/b383949/preprocessing_script/remapping_script_level.sh"

#-----------------
# Functions
#-----------------

submit_step1() {
    echo "Submitting step1 for region $REGION: $SCRIPT_region_depth..."
    STEP1_JOBID=$(sbatch --parsable "$SCRIPT_region_depth" "$MODEL" "$VAR" "$REGION" "$DEPTH_MODE" "$DEPTH" "$DEPTH_MIN" "$DEPTH_MAX")
    echo "Step1 submitted with JobID $STEP1_JOBID"
}

wait_step1() {
    local donefile="$1"
    echo "Waiting for $donefile to appear..."
    while [ ! -f "$donefile" ]; do
        echo "Still waiting..."
        sleep 5
    done
    echo "$donefile found — step1 complete."
}

################################################### NEEDS AN UPDATE TO THE NEW DEPTH RANGE OPTION!
submit_masking() {
    if [[ "$DEPTH_MODE" == "single" ]]; then
    	if [[ "$MODEL" == "UKESM" && ("$VAR" == "so" || "$VAR" == "thetao") ]]; then
        	echo "Masking required for $MODEL + $VAR"
		bash "$SCRIPT_CREATE_MASK" 
        	CLIP_JOBID=$(sbatch --parsable "$SCRIPT_CLIP2_MASK" "$MODEL" "$VAR" "$DEPTH_MODE" "$DEPTH" "$DEPTH_MIN" "$DEPTH_MAX")
        	echo "Masking  job submitted: $CLIP_JOBID"
    	else
        	echo "No masking needed for $MODEL + $VAR"
        	CLIP_JOBID=$STEP1_JOBID
    	fi
     else
	echo "The masking process still needs to be updated for UKESM OCEAN! keep that in mind when processing UKESM!"
	CLIP_JOBID=$STEP1_JOBID
     fi
}

submit_remap() {
    echo "Submitting remap job..."

    REMAP_JOBID=$(sbatch --parsable \
        --dependency=afterok:$CLIP_JOBID \
        "$SCRIPT_remap" \
        "$MODEL" "$VAR" "$REGION" "$DEPTH_TAG")

    echo "Remap job submitted with dependency on $CLIP_JOBID: $REMAP_JOBID"
}

#-----------------
# Main execution
#-----------------

submit_step1
wait_step1  "./step1_done_${MODEL}_${VAR}"
submit_masking
submit_remap

echo "Pipeline submitted. Check SLURM for job progress."
rm "./step1_done_${MODEL}_${VAR}"
