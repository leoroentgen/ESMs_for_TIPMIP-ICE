#!/bin/bash
#SBATCH --job-name=merging_files_ECE
#SBATCH --partition=shared
#SBATCH --mem=16G
#SBATCH --time=04:00:00                 
#SBATCH --output=merging_%j.out
#SBATCH --error=merging_%j.err

module load cdo 

VAR="pr"

if [[ "$VAR" == "so" || "$VAR" == "thetao" ]]; then
    BASE_DOMAIN="OPmon"
    EXTENSION="Lev"

elif [[ "$VAR" == "mlotst" ]]; then
    BASE_DOMAIN="OPmon"
    EXTENSION=""
	
elif [[ "$VAR" == "siconc" || "$VAR" == "sivol" ]]; then
    BASE_DOMAIN="SImon"
    EXTENSION=""
else
    BASE_DOMAIN="APmon"
    EXTENSION=""
fi

# Define EC-Earth input directories (prefix → path)
declare -A INPUT_DIRS=(
 [EC1_up2p0]="/work/bm1448/upload/optimesm/EC-Earth3-ESM-1/esm-up2p0/r1i1p1f1/${BASE_DOMAIN/%mon/Pmon}${EXTENSION}/${VAR}/"
 #[EC_piControl]="/work/bm1448/upload/optimesm/EC-Earth3-ESM-1/esm-piControl/r1i1p1f1/${BASE_DOMAIN/%mon/Pmon}${EXTENSION}/${VAR}/"
 #[EC_up2p0-gwl2p0]="/work/bm1448/upload/optimesm/EC-Earth3-ESM-1/esm-up2p0-gwl2p0/r1i1p1f1/${BASE_DOMAIN/%mon/Pmon}${EXTENSION}/${VAR}/"
 #[EC_up2p0-gwl4p0]="/work/bm1448/upload/optimesm/EC-Earth3-ESM-1/esm-up2p0-gwl4p0/r1i1p1f1/${BASE_DOMAIN/%mon/Pmon}${EXTENSION}/${VAR}/"
 #[EC1_up2p0]="/work/bm1448/upload/optimesm/EC-Earth3-ESM-1/esm-up2p0/r1i1p1f1/${BASE_DOMAIN}${EXTENSION}/${VAR}/"
 [EC_piControl]="/work/bm1448/upload/optimesm/EC-Earth3-ESM-1/esm-piControl/r1i1p1f1/${BASE_DOMAIN}${EXTENSION}/${VAR}/"
)


for PREFIX in "${!INPUT_DIRS[@]}"; do
    # Check whether the prefix includes 'piControl'
    if [[ "$PREFIX" == *"piControl"* ]]; then
	echo "This is a piControl experiment"
        declare -A PERIODS=(
      	[1850_1949]="1850-1949"
      	[1950_2049]="1950-2049"
     	[2050_2149]="2050-2149"
      	[2150_2249]="2150-2249"
      	[2250_2349]="2250-2349"
      	[2350_2450]="2350-2450"
	)
    elif [[ "$PREFIX" == *"up2p0-gwl2p0" || "$PREFIX" == *"up2p0-gwl4p0" ]]; then
	echo "This is a zero emission experiment"
        declare -A PERIODS=(
	#[1850_1899]="1850-1899"
        #[1900_1949]="1900-1949"
        [1951_1999]="1951-1999"
        [2000_2014]="2000-2014"
        [2015_2049]="2015-2049"
        [2050_2149]="2050-2149"
        [2150_2249]="2150-2249"
	[2250_2349]="2250-2349"
	[2350_2450]="2350-2450"
        )

     elif [[ "$PREFIX" == *"up2p0" ]]; then
	echo "This is a pos emission experiment"
        declare -A PERIODS=(
        [1850_1899]="1850-1899"
        [1900_1949]="1900-1949"
        [1950_1999]="1950-1999"
        [2000_2014]="2000-2014"
        [2015_2049]="2015-2049"
        [2050_2099]="2050-2099"
	[2100_2149]="2100-2149"
	[2150_2199]="2150-2199"
        )
     else
    	echo "This is a historical/esm-hist experiment"
    	declare -A PERIODS=(
      	[1850_1899]="1850-1899"
      	[1900_1949]="1900-1949"
      	[1950_1999]="1950-1999"
      	[2000_2014]="2000-2014"
    	)
    fi

    INPUT_DIR="${INPUT_DIRS[$PREFIX]}"
    
    # Output directory
    OUT_DIR="/scratch/b/b383949/EC_merged/${VAR}/${PREFIX}/"
    mkdir -p "$OUT_DIR"
    
    #set a flag if the data is already available for this prefix
    DONE_FLAG="$OUT_DIR/.done"

    if [[ -f "$DONE_FLAG" ]]; then
        echo "Experiment already completed — skipping $PREFIX"
        continue
    fi
    
    echo "Processing $PREFIX ($INPUT_DIR)"

    FILELIST=$(find "$INPUT_DIR" -type f -name "*.nc" | sort) 
    if [[ -z "$FILELIST" ]]; then 
        echo "No NetCDF files found for $PREFIX — skipping." 
        continue 
    fi
    
    merged_temp="${OUT_DIR}/${PREFIX}_${VAR}_merged_temp.nc"

    # Only create merged file if it doesn't already exist
    if [[ -f "$merged_temp" ]]; then
        echo "Found existing merged file: $merged_temp — use it to select the periods."
    else
        echo "Merging files into $merged_temp ..."
        cdo  -P 4 mergetime $FILELIST "$merged_temp"

    fi    

    for key in "${!PERIODS[@]}"; do
        start=${PERIODS[$key]%-*}
        end=${PERIODS[$key]#*-}

        outfile="${OUT_DIR}/${PREFIX}_${VAR}_${start}_${end}.nc"
	
	if [[ -f "$outfile" ]]; then
	    echo "$outfile already created"
	else
             # select only the years in the range
            cdo selyear,${start}/${end} "$merged_temp" "$outfile" 
        fi
    done

    touch "$DONE_FLAG"
    # Optional: remove temporary merged file
    # rm "$merged_temp"

done

