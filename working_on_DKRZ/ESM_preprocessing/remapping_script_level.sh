#!/bin/bash
#SBATCH --job-name=remapping
#SBATCH --time=00:30:00               # time limit: 1 hour
#SBATCH --error=remap_%j.err            # standard error file
#SBATCH --output=remap_%j.out           # standard output file
#SBATCH --partition=shared        # partition name

module load cdo

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" | tee -a "$PIPELINE_LOG"
}

MODEL="$1"
VAR="$2"
REGION="$3"
DEPTH_TAG="$4"

# Check arguments
if [[ -z "$MODEL" || -z "$VAR" || -z "$REGION" || -z "$DEPTH_TAG" ]]; then
    echo "Usage: $0 <model> <variable> <region> <depth_tag>"
    exit 1
fi

echo "Remapping is started for Variable $VAR of Model $MODEL on Depth $DEPTH"

if [[ "$REGION" == "SO" ]]; then
	GRID_FILE="./south_polar_stereographic_grid_25.txt"
elif [[ "$REGION" == "NO" ]]; then
	GRID_FILE="./north_polar_stereographic_grid_25.txt"
else
	echo "Region is not known to this analysis"
fi


if [[ "$MODEL" == "GFDL" ]]; then
        WORKDIR="/scratch/b/b383949/GFDL_${REGION}"
        # --- INPUT DIRECTORIES ---
        declare -A INPUT_DIRS=(
            #GFDL runs
            [GFDL_up2p0]="/${WORKDIR}/GFDL_up2p0_ocean/"
            #[GFDL_up2p0-gwl2p0]="/${WORKDIR}/GFDL_up2p0-gwl2p0_ocean/"
            #[GFDL_up2p0-gwl4p0]="/${WORKDIR}/GFDL_up2p0-gwl4p0_ocean/"
            [GFDL_piControl]="/${WORKDIR}/GFDL_piControl_ocean/"
        )
elif [[ "$MODEL" == "NORESM" ]]; then
        WORKDIR="/scratch/b/b383949/NORESM_${REGION}"
        # --- INPUT DIRECTORIES ---
        declare -A INPUT_DIRS=(
            #NORESM runs
            [NORESM_up2p0]="/${WORKDIR}/NORESM_up2p0_ocean/"
            #[NORESM_up2p0-swl2p0]="/${WORKDIR}/NORESM_up2p0-swl2p0_ocean/"
            #[NORESM_up2p0-swl4p0]="/${WORKDIR}/NORESM_up2p0-swl4p0_ocean/"
            #[NORESM_piControl]="/${WORKDIR}/NORESM_piControl_ocean/"
        )
elif [[ "$MODEL" == "MIROC" ]]; then
        WORKDIR="/scratch/b/b383949/MIROC_${REGION}"
        # --- INPUT DIRECTORIES ---
        declare -A INPUT_DIRS=(
            #MIROC runs
            [MIROC_up2p0]="/${WORKDIR}/MIROC_up2p0_ocean/"
            #[MIROC_up2p0-gwl2p0]="/${WORKDIR}/MIROC_up2p0-gwl2p0_ocean/"
            #[MIROC_up2p0-gwl4p0]="/${WORKDIR}/MIROC_up2p0-gwl4p0_ocean/"
	    [MIROC_piControl]="/${WORKDIR}/MIROC_piControl_ocean/"
        )

elif [[ "$MODEL" == "ACCESS" ]]; then
        WORKDIR="/scratch/b/b383949/ACCESS_${REGION}"
        # --- INPUT DIRECTORIES ---
        declare -A INPUT_DIRS=(
            #ACCESS runs
            [ACCESS_up2p0]="/${WORKDIR}/ACCESS_up2p0_ocean/"
            [ACCESS_piControl]="/${WORKDIR}/ACCESS_piControl_ocean/"
            #[ACCESS_up2p0-gwl2p0]="/${WORKDIR}/ACCESS_up2p0-gwl2p0_ocean/"
            #[ACCESS_up2p0-gwl4p0]="/${WORKDIR}/ACCESS_up2p0-gwl4p0_ocean/"
        )

elif [[ "$MODEL" == "EC" ]]; then
        WORKDIR="/scratch/b/b383949/EC_${REGION}"
        # --- INPUT DIRECTORIES ----
        declare -A INPUT_DIRS=(
             #ECE3 runs
             [EC_up2p0]="/${WORKDIR}/EC_up2p0_ocean/"
             [EC_piControl]="/${WORKDIR}/EC_piControl_ocean/"
             #[EC_up2p0-gwl2p0]="/${WORKDIR}/EC_up2p0-gwl2p0_ocean/"
             #[EC_up2p0-gwl4p0]="/${WORKDIR}/EC_up2p0-gwl4p0_ocean/"
	)
elif [[ "$MODEL" == "IPSL" ]]; then
        WORKDIR="/scratch/b/b383949/IPSL_${REGION}"
        # --- INPUT DIRECTORIES ----
        declare -A INPUT_DIRS=(
             #ipsl runs
             [IPSL_up2p0]="/${WORKDIR}/IPSL_up2p0_ocean/"
             [IPSL_piControl]="/${WORKDIR}/IPSL_piControl_ocean/"
             #[IPSL_up2p0-gwl2p0]="/${WORKDIR}/IPSL_up2p0-gwl2p0_ocean/"
             #[IPSL_up2p0-gwl4p0]="/${WORKDIR}/IPSL_up2p0-gwl4p0_ocean/"
        )
elif [[ "$MODEL" == "GISS" ]]; then
        WORKDIR="/scratch/b/b383949/GISS_${REGION}"
        # --- INPUT DIRECTORIES ----
        declare -A INPUT_DIRS=(
             #giss runs
             [GISS_up2p0]="/${WORKDIR}/GISS_up2p0_ocean/"
             [GISS_piControl]="/${WORKDIR}/GISS_piControl_ocean/"
             #[GISS_up2p0-gwl2p0]="/${WORKDIR}/GISS_up2p0-gwl2p0_ocean/"
             #[GISS_up2p0-gwl4p0]="/${WORKDIR}/GISS_up2p0-gwl4p0_ocean/"
        )
elif [[ "$MODEL" == "UK" ]]; then
        WORKDIR="/scratch/b/b383949/UK_${REGION}"
        # --- INPUT DIRECTORIES ----
        declare -A INPUT_DIRS=(
             #uk runs
             [UK_up2p0]="/${WORKDIR}/UK_up2p0_ocean/"
             [UK_piControl]="/${WORKDIR}/UK_piControl_ocean/"
        )

else
    	echo "No model with this name $MODEL found for remapping"
fi

date


TOTAL_CORES=$SLURM_NTASKS_PER_NODE
MAX_JOBS=8
THREADS_PER_JOB=$(( TOTAL_CORES / MAX_JOBS ))

echo "Running $MAX_JOBS files in parallel, each with $THREADS_PER_JOB threads."

echo "DEPTH_TAG=$DEPTH_TAG"

for PREFIX in "${!INPUT_DIRS[@]}"; do
    INPUT_DIR="${INPUT_DIRS[$PREFIX]}/${DEPTH_TAG}"

    echo "Checking: $INPUT_DIR"

    if [[ ! -d "$INPUT_DIR" ]]; then
        echo "Directory missing!"
        continue
    fi
done

# Loop over all prefixes
for PREFIX in "${!INPUT_DIRS[@]}"; do
    INPUT_DIR="${INPUT_DIRS[$PREFIX]}/${DEPTH_TAG}"

    echo "Processing files in directory: $INPUT_DIR for prefix: $PREFIX"

    for file in "${INPUT_DIR}"/*"${VAR}"*"${REGION}".nc; do
        if [[ -f "$file" ]]; then

            output_file="${file%.nc}_PS25.nc"
            echo "Processing $file..."

#            if [[ "$MODEL" == "MIROC" ]]; then
#                cdo -P "$THREADS_PER_JOB" -selname,"$VAR" \
#                    -remapdis,"$GRID_FILE" "$file" "$output_file" &
            cdo -P "$THREADS_PER_JOB" \
                remapbil,"$GRID_FILE" "$file" "$output_file" &
#            fi

            while [ "$(jobs -rp | wc -l)" -ge "$MAX_JOBS" ]; do
                sleep 1
            done

        else
            echo "No files found in $INPUT_DIR for $PREFIX"
        fi
    done

    wait
    INPUT_COUNT=$(find "$INPUT_DIR" -type f -name "*.nc" | wc -l)
    OUTPUT_COUNT=$(find "$INPUT_DIR" -type f -name "*PS25.nc" | wc -l)

    log "REMAP CHECK: input=$INPUT_COUNT output=$OUTPUT_COUNT"

    if [[ "$INPUT_COUNT" -ne "$OUTPUT_COUNT" ]]; then
        log "WARNING: remap loss detected"
    fi

done
date 
echo "All files processsed!"

