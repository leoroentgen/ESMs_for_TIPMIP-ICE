#!/bin/bash
#SBATCH --job-name=selection
#SBATCH --time=00:30:00
#SBATCH --mem=1G
#SBATCH --output=selection_%A.out
#SBATCH --error=selection_%A.err
#SBATCH --partition=shared

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" | tee -a "$PIPELINE_LOG"
}

#--------------------------------------------------------------------------------
# This program selects one vertical level and the Southern or Northern Ocean domain of the ESM output
# it utilizes the program process_one_file.sh to parallelize processes
#--------------------------------------------------------------------------------

MODEL="$1"
VAR="$2"
REGION="$3"
DEPTH_MODE="$4"
DEPTH="$5" 
DEPTH_MIN="$6" 
DEPTH_MAX="$7"

# Check arguments
if [[ -z "$MODEL" || -z "$VAR" || -z "$REGION" || -z "$DEPTH_MODE" || -z "$DEPTH" || -z "$DEPTH_MIN" || -z "$DEPTH_MAX" ]]; then
    echo "Usage: $0 <model> <variable> <region> <depth_mode> <depth> <depth_min> <depth_max>"
    exit 1
fi

if [[ "$VAR" == "so" || "$VAR" == "thetao" ]]; then
    BASE_DOMAIN="Omon"
    EXTENSION="Lev"
	if [[ "$MODEL" == "ACCESS" ]]; then
		EXTENSION=""
	elif [[ "$MODEL" == "NORESM" ]]; then
                EXTENSION=""
	elif [[ "$MODEL" == "GFDL" ]]; then
		BASE_DOMAIN="OPmon"
	elif [[ "$MODEL" == "MIROC" ]]; then
		BASE_DOMAIN="OPmon"     
        elif [[ "$MODEL" == "EC" ]]; then
                BASE_DOMAIN="OPmon"
        elif [[ "$MODEL" == "GISS" ]]; then
                BASE_DOMAIN="OPmon"
        fi

elif [[ "$VAR" == "mlotst" ]]; then
    BASE_DOMAIN="Omon"
    EXTENSION=""
  
        if [[ "$MODEL" == "GFDL" ]]; then
                BASE_DOMAIN="OPmon"
        elif [[ "$MODEL" == "MIROC" ]]; then
                BASE_DOMAIN="OPmon"
        elif [[ "$MODEL" == "EC" ]]; then
                BASE_DOMAIN="OPmon"
        elif [[ "$MODEL" == "GISS" ]]; then
                BASE_DOMAIN="OPmon"
        fi


elif [[ "$VAR" == "siconc" || "$VAR" == "sivol" ]]; then
    BASE_DOMAIN="SImon"
    EXTENSION=""

else
    BASE_DOMAIN="Amon"
    EXTENSION=""
    if [[ "$MODEL" == "MIROC" ]]; then
	BASE_DOMAIN="APmon"
    elif [[ "$MODEL" == "GFDL" ]]; then
        BASE_DOMAIN="APmon"
    elif [[ "$MODEL" == "GISS" ]]; then
        BASE_DOMAIN="APmon"
    elif [[ "$MODEL" == "ACCESS" ]]; then
	BASE_DOMAIN="day"    
    fi
fi

echo "$MODEL"

            
if [[ "$MODEL" == "GFDL" ]]; then
	WORKDIR="/work/bm1448/upload/urshe/TIPMIP/UBERN/GFDL-ESM2M/"
	# --- INPUT DIRECTORIES ---
	declare -A INPUT_DIRS=(
            #GFDL runs 
            [GFDL_up2p0]="/${WORKDIR}/esm-up2p0/r1i1p1f1/${BASE_DOMAIN}${EXTENSION}/${VAR}/"
            #[GFDL_up2p0-gwl2p0]="/${WORKDIR}/esm-up2p0-gwl2p0/r1i1p1f1/${BASE_DOMAIN}${EXTENSION}/${VAR}/"
            #[GFDL_up2p0-gwl4p0]="/${WORKDIR}/esm-up2p0-gwl40/r1i1p1f1/${BASE_DOMAIN}${EXTENSION}/${VAR}/"
            [GFDL_piControl]="/${WORKDIR}/esm-piControl/r1i1p1f1/${BASE_DOMAIN}${EXTENSION}/${VAR}/"
        )

elif [[ "$MODEL" == "NORESM" ]]; then
        WORKDIR="/work/bm1448/upload/tipesm/NorESM2-LM"
	if [[ "$VAR" == "thetao" || "$VAR" == "so" ]]; then
		GRID_ID="gr"
	else
		GRID_ID="gn"
	fi

        # --- INPUT DIRECTORIES ---
        declare -A INPUT_DIRS=(
            #NORESM runs  
	    # Noresm runs 
            [NORESM_up2p0]="/${WORKDIR}/esm-up2p0/v20251010/"
	    #[NORESM_piControl]="/${WORKDIR}/esm-piControl/r1i1p1f1/${BASE_DOMAIN}${EXTENSION}/${VAR}/${GRID_ID}/"
            #[NORESM_up2p0-swl2p0]="/${WORKDIR}/esm-up2p0-swl2p0/v20251009/"
            #[NORESM_up2p0-swl4p0]="/${WORKDIR}/esm-up2p0-swl4p0/v20251010/"
        )

elif [[ "$MODEL" == "MIROC" ]]; then
	WORKDIR="/work/bm1448/upload/abemnb/CMIP6Plus/"
	# --- INPUT DIRECTORIES ---
	declare -A INPUT_DIRS=(
	    #MIROC runs
	    [MIROC_up2p0]="/${WORKDIR}//TIPMIP/MIROC/MIROC-ES2L/esm-up2p0/r1i1p1f1/${BASE_DOMAIN}${EXTENSION}/${VAR}/"
	    #[MIROC_up2p0-gwl2p0]="/${WORKDIR}/TIPMIP/MIROC/MIROC-ES2L/esm-up2p0-gwl2p0/r1i1p1f1/${BASE_DOMAIN}${EXTENSION}/${VAR}/"
	    #[MIROC_up2p0-gwl4p0]="/${WORKDIR}/TIPMIP/MIROC/MIROC-ES2L/esm-up2p0-gwl4p0/r1i1p1f1/${BASE_DOMAIN}${EXTENSION}/${VAR}/"
	    #[MIROC_piControl]="/${WORKDIR}/CMIP/MIROC/MIROC-ES2L/esm-piControl/r1i1p1f1/${BASE_DOMAIN}${EXTENSION}/${VAR}/"
	)

elif [[ "$MODEL" == "ACCESS" ]]; then
	WORKDIR="/work/bm1448/upload/tipesm/ACCESS-ESM1-5"
	# --- INPUT DIRECTORIES ---
        declare -A INPUT_DIRS=(
            #ACCESS runs
            [ACCESS_up2p0]="/${WORKDIR}/esm-up2p0/r1i1p1f1/${BASE_DOMAIN}${EXTENSION}/${VAR}/"
            #[ACCESS_piControl]="/pool/data/CMIP6/data/CMIP/CSIRO/ACCESS-ESM1-5/esm-piControl/r1i1p1f1/${BASE_DOMAIN}${EXTENSION}/${VAR}/"
            #[ACCESS_up2p0-gwl2p0]="/${WORKDIR}/esm-up2p0-gwl2p0/r1i1p1f1/${BASE_DOMAIN}${EXTENSION}/${VAR}/"
            #[ACCESS_up2p0-gwl4p0]="/${WORKDIR}/esm-up2p0-gwl4p0/r1i1p1f1/${BASE_DOMAIN}${EXTENSION}/${VAR}/"
        )

elif [[ "$MODEL" == "EC" ]]; then
	#WORKDIR="/work/bm1448/upload/optimesm/EC-Earth3-ESM-1"
	WORKDIR="/scratch/b/b383949/EC_merged/${VAR}"
	# --- INPUT DIRECTORIES ----
	declare -A INPUT_DIRS=(
	     #ECE3 runs
	     [EC_up2p0]="/${WORKDIR}/EC1_up2p0/"
	     [EC_piControl]="/${WORKDIR}/EC_piControl/"
	     #[EC_up2p0-gwl2p0]="/${WORKDIR}/EC_up2p0-gwl2p0/"
	     #[EC_up2p0-gwl4p0]="/${WORKDIR}/EC_up2p0-gwl4p0/"
	)	
	
elif [[ "$MODEL" == "IPSL" ]]; then
        WORKDIR="/work/bm1448/upload/tipesm/IPSL-CM6-ESMCO2"
        # --- INPUT DIRECTORIES ----
        declare -A INPUT_DIRS=(
             #ipsl runs
             [IPSL_up2p0]="/${WORKDIR}/esm-up2p0/r1i2p3f1/${BASE_DOMAIN}/${VAR}/"
             #[IPSL_piControl]="/${WORKDIR}/esm-piControl/r1i2p3f1/${BASE_DOMAIN}/${VAR}/"
             #[IPSL_up2p0-gwl2p0]="/${WORKDIR}/esm-up2p0-gwl2p0/r1i2p3f1/${BASE_DOMAIN}/${VAR}/"
             #[IPSL_up2p0-gwl4p0]="/${WORKDIR}/esm-up2p0-gwl4p0/r1i2p3f1/${BASE_DOMAIN}/${VAR}/"
        )

elif [[ "$MODEL" == "GISS" ]]; then
        WORKDIR="/work/bm1448/upload/NASA-GISS/GISS-E2-1-G-CC2/"
        # --- INPUT DIRECTORIES ----
        declare -A INPUT_DIRS=(
             #giss runs
             [GISS_up2p0]="/${WORKDIR}/esm-up2p0/r1i1p1f3/${BASE_DOMAIN}${EXTENSION}/${VAR}/"
             #[GISS_piControl]="/${WORKDIR}/esm-piControl/r1i1p1f3/${BASE_DOMAIN}${EXTENSION}/${VAR}/"
             #[GISS_up2p0-gwl2p0]="/${WORKDIR}/esm-up2p0-gwl2p0/r1i1p1f3/${BASE_DOMAIN}${EXTENSION}/${VAR}/"
             #[GISS_up2p0-gwl4p0]="/${WORKDIR}/esm-up2p0-gwl4p0/r1i1p1f3/${BASE_DOMAIN}${EXTENSION}/${VAR}/"
        )
/work/bm1448/upload/optimesm/UKESM1-2/esm-up2p0/r1i1p1f1/Amon/tas/gn/v20241216
elif [[ "$MODEL" == "UK" ]]; then
        WORKDIR="/work/bm1448/upload/optimesm/UKESM1-2/"
        # --- INPUT DIRECTORIES ----
	if [[ "$VAR" == "thetao" || "$VAR" == "so" ]]; then # ocean needs previous preparation of masking the land areas
		echo "The UKESM ocean data has been preprocessed to apply land masking"
		declare -A INPUT_DIRS=(
                     #ukesm runs
                     [UK_up2p0]="/work/bm1448/analysis/lroentgen/UKESM_masking/data/UK_up2p0/"
                     [UK_piControl]="/work/bm1448/analysis/lroentgen/UKESM_masking/data/UK_piControl/"
                )
	
	else
                declare -A INPUT_DIRS=(
                     #ukesm runs
                     [UK_up2p0]="/${WORKDIR}/esm-up2p0/r1i1p1f1/${BASE_DOMAIN}${EXTENSION}/${VAR}/"
                     [UK_piControl]="/${WORKDIR}/esm-piControl/r1i1p1f1/${BASE_DOMAIN}${EXTENSION}/${VAR}/"
                )
	fi
else
	echo "No valid model selected"
fi

jobids=()   # collect all job IDs here
for PREFIX in "${!INPUT_DIRS[@]}"; do
    # --- SUBMIT ARRAY JOBS ---
    INPUT_DIR="${INPUT_DIRS[$PREFIX]}"
    
    FILELIST="/home/b/b383949/filelists_esms/${PREFIX}-${VAR}-filelist.txt"

    if [[ "$MODEL" == "NORESM" && ( "$VAR" == "thetao" || "$VAR" == "so" ) ]]; then    # NORESM puts all variables in one folder so we need to sort here especally for the rigth depth levels when ocean values (gr)
	find "$INPUT_DIR" -mindepth 0 -maxdepth 3 -type f -name "${VAR}_*gr*.nc" | sort > "$FILELIST"
	
    elif [[ "$MODEL" == "UK" && ( "$VAR" == "thetao" || "$VAR" == "so" ) ]]; then	# UKESM data has different filenames for the ocean since it has been preprocessed
    	find "$INPUT_DIR" -mindepth 0 -maxdepth 3 -type f -name "*${VAR}_*_reduced_masked.nc" | sort > "$FILELIST"

    else
    	find "$INPUT_DIR" -mindepth 0 -maxdepth 3 -type f -name "*${VAR}_*.nc" | sort > "$FILELIST"
    fi 

    NFILES=$(wc -l < "$FILELIST")
    if [[ $NFILES -eq 0 ]]; then
       	echo "No NetCDF files found for $PREFIX ($INPUT_DIR), skipping."
       	continue
    fi

    # Remove any entries containing "_day_" for NORESM, since Amon is also available here
    if [[ "$MODEL" == "NORESM" ]]; then
	    grep -v '_day_' "$FILELIST" > "${FILELIST}.tmp" && mv "${FILELIST}.tmp" "$FILELIST"
    fi
    
    args=("$PREFIX" "$VAR" "$BASE_DOMAIN" "$REGION" "$MODEL" "$DEPTH_MODE")

    if [[ "$DEPTH_MODE" == "single" ]]; then
    	log "Submitting $NFILES array jobs for $PREFIX ($INPUT_DIR) with depth mode $DEPTH_MODE for depth $DEPTH m"
    	args+=("$DEPTH")

    elif [[ "$DEPTH_MODE" == "range" ]]; then
    	log "Submitting $NFILES array jobs for $PREFIX ($INPUT_DIR) with depth mode $DEPTH_MODE for depth range $DEPTH_MIN m to $DEPTH_MAX m"
    	args+=("$DEPTH_MIN" "$DEPTH_MAX")

    elif [[ "$DEPTH_MODE" == "none" ]]; then
    	log "Submitting $NFILES array jobs for $PREFIX ($INPUT_DIR) with depth mode $DEPTH_MODE, so on the one given atmospheric level."
    	:
    else
    	log "Unknown DEPTH_MODE: $DEPTH_MODE"
    	exit 1
    fi

    jid=$(sbatch --parsable --array=1-${NFILES}%8 process_one_file.sh "${args[@]}")	

    echo "$PREFIX submitted with JobID: $jid"
    jobids+=("$jid")

done

# --- WAIT FOR ALL ARRAY JOBS TO FINISH ---
echo "Waiting for all step1 jobs to complete..."
echo "JobIDs: ${jobids[*]}"
echo

while true; do
    active=0

    for jid in "${jobids[@]}"; do
        running=$(squeue --jobs "$jid" --noheader | wc -l)

        if [[ $running -gt 0 ]]; then
            active=1
            echo "  Job $jid still running or pending ($running tasks)..."
        fi
    done

    if [[ $active -eq 0 ]]; then
        echo
        echo "All array jobs completed."
        break
    fi

    sleep 20
    echo
done

touch "step1_done_${MODEL}_${VAR}"
echo "step1_done_${MODEL}_${VAR} created"

