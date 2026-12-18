#!/bin/bash
#SBATCH --job-name=processing
#SBATCH --time=01:00:00
#SBATCH --mem=8G
#SBATCH --output=processing_%A_%a.out
#SBATCH --error=processing_%A_%a.err
#SBATCH --partition=shared

module load cdo

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" | tee -a "$PIPELINE_LOG"
}

PREFIX="$1"
VAR="$2"
DOMAIN="$3"
REGION="$4"
MODEL="$5"
DEPTH_MODE="$6"

echo "PREFIX=$PREFIX VAR=$VAR DOMAIN=$DOMAIN REGION=$REGION MODEL=$MODEL DEPTH_MODE=$DEPTH_MODE"

if [[ -z "$PREFIX" || -z "$VAR" || -z "$DOMAIN" || -z "$REGION" || -z "$MODEL" || -z "$DEPTH_MODE" ]]; then
    echo "Missing required base arguments"
    exit 1
fi

case "$DEPTH_MODE" in
    single)
        if [[ -z "${7:-}" ]]; then
            echo "single mode requires DEPTH"
            exit 1
        fi
        DEPTH="$7"
        ;;

    range)
        if [[ -z "${7:-}" || -z "${8:-}" ]]; then
            echo "range mode requires DEPTH_MIN and DEPTH_MAX"
            exit 1
        fi
        DEPTH_MIN="$7"
        DEPTH_MAX="$8"
        ;;

    none)
        # nothing required
        ;;

    *)
        echo "Invalid DEPTH_MODE: $DEPTH_MODE"
        exit 1
        ;;
esac


[[ "$DEPTH_MODE" == "single" ]] && echo "DEPTH=$DEPTH"
[[ "$DEPTH_MODE" == "range" ]] && echo "DEPTH_MIN=$DEPTH_MIN DEPTH_MAX=$DEPTH_MAX"


# Make sure filelist.txt exists
FILELIST="/home/b/b383949/filelists_esms/$PREFIX-$VAR-filelist.txt"
if [[ ! -f "$FILELIST" ]]; then
    echo "ERROR: filelist.txt not found at $FILELIST"
    exit 1
fi

# Pick the file for this array task
FILE=$(sed -n "${SLURM_ARRAY_TASK_ID}p" "$FILELIST")
if [[ ! -f "$FILE" ]]; then
    echo "ERROR: File does not exist: $FILE"
    exit 1
fi

if [[ "$DEPTH_MODE" == "single" ]]; then
    DEPTH_TAG="level_${DEPTH}"

elif [[ "$DEPTH_MODE" == "range" ]]; then
    DEPTH_TAG="depth_${DEPTH_MIN}-${DEPTH_MAX}"

elif [[ "$DEPTH_MODE" == "none" ]]; then
    DEPTH_TAG="level_0"
fi

BASENAME=$(basename "$FILE" .nc)
OUTPUT_DIR="/scratch/b/b383949/${MODEL}_${REGION}/${PREFIX}_ocean/${DEPTH_TAG}"
mkdir -p "$OUTPUT_DIR"
OUTPUT_FILE="${OUTPUT_DIR}/${PREFIX}_${BASENAME}_${REGION}.nc"

if [[ -f "$OUTPUT_FILE" ]]; then
    echo "$OUTPUT_FILE already exists, skipping"
else

    SCRATCH_FILE="$FILE"
    echo "Processing array task $SLURM_ARRAY_TASK_ID: $SCRATCH_FILE -> $OUTPUT_FILE"

    TMP_OUT="${OUTPUT_FILE}.tmp.${SLURM_JOB_ID}"

    # -----------------------------
    # Build vertical operator once
    # -----------------------------
    VERT_OP=""

    if [[ "$DEPTH_MODE" == "single" ]]; then
        VERT_OP="-sellevel,$DEPTH"

    elif [[ "$DEPTH_MODE" == "range" ]]; then
        # depth interval selection
        # NOTE: assumes depth coordinate exists OR CDO supports seldepth for this file
	# get all levels
	ALL_LEVELS=$(cdo showlevel "$SCRATCH_FILE")

	# filter levels within range
	LEVELS=$(echo "$ALL_LEVELS" | tr ' ' '\n' | awk -v min="$DEPTH_MIN" -v max="$DEPTH_MAX" '$1>=min && $1<=max' | paste -sd "," -)        
	echo "$LEVELS"
	if [[ -z "$LEVELS" ]]; then
    		echo "No vertical levels found in range $DEPTH_MIN-$DEPTH_MAX for $SCRATCH_FILE"
    		exit 1
	fi       
	VERT_OP="-sellevel,$LEVELS"
	
    elif [[ "$DEPTH_MODE" == "none" ]]; then
        VERT_OP=""
    fi

    # -----------------------------
    # Regional lat-lon selection
    # -----------------------------
    if [[ "$REGION" == "SO" ]]; then
        LATBOX="-90,-60"
    elif [[ "$REGION" == "NO" ]]; then
        LATBOX="50,90"
    else
  	echo "Invalid REGION"
    	exit 1
    fi

    # -----------------------------
    # Core processing
    # -----------------------------
    if [[ "$MODEL" == "ACCESS" && "$DOMAIN" == "day" ]]; then
        echo "Atmosphere variable detected (ACCESS day): skipping vertical selection"
        cdo monmean -sellonlatbox,-180,180,$LATBOX \
            "$SCRATCH_FILE" "$TMP_OUT" && mv "$TMP_OUT" "$OUTPUT_FILE"

    else
        if [[ "$DEPTH_MODE" == "range" ]]; then
            # thickness-aware mean if available (best option)
            cdo vertavg $VERT_OP -sellonlatbox,-180,180,$LATBOX \
                "$SCRATCH_FILE" "$TMP_OUT" && mv "$TMP_OUT" "$OUTPUT_FILE"
        else
            # single or none
            cdo $VERT_OP -sellonlatbox,-180,180,$LATBOX \
                "$SCRATCH_FILE" "$TMP_OUT" && mv "$TMP_OUT" "$OUTPUT_FILE"
        fi
    fi

    status=$?
    if [[ $status -ne 0 ]]; then
        echo "Error processing $FILE"
        rm -f "$OUTPUT_FILE"
        exit $status
    fi

fi


