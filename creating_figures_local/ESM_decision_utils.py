import numpy as np
import xarray as xr
import os
from pathlib import Path
import scipy as sp
import netCDF4
import subprocess
from tqdm import tqdm
from dask.distributed import Client
import re
import pandas as pd
import matplotlib.pyplot as plt
from matplotlib.colors import ListedColormap
from mpl_toolkits.axes_grid1.inset_locator import inset_axes



#--------------------------------------------------------------------------------------
# Data preparation
# -------------------------------------------------------------------------------------

# Load the data for the basin map 
def load_helper_data(hpc):
    if hpc == 'CINECA':
        ROOT_DIR = '/g100/home/userexternal/lroentge/'
    elif hpc == 'LEVANTE':
        ROOT_DIR = '/home/b/b383949'
    elif hpc == 'local':
        ROOT_DIR = '/dmidata/users/leonie/'
    print(ROOT_DIR)
        
    bedmachine = xr.open_dataset(f'{ROOT_DIR}/data/bedmachine/BedMachineAntarctica-v3.nc')
    pico_basins  = xr.open_dataset(f'{ROOT_DIR}/data/data_Nicola_2025/PICO_basins_adjusted.8km_PS25.nc')
    bedmachine_aligned = bedmachine.mask.interp_like(pico_basins, method="linear")
    bedmachine_aligned_surface = bedmachine.surface.interp_like(pico_basins, method="linear")
    bedmachine_aligned_bed = bedmachine.bed.interp_like(pico_basins, method="linear")
    schmidtko = xr.open_dataset(f'{ROOT_DIR}/data/schmidtko/schmidtko_ocean_input_potentialtemps_PS25.nc', decode_times=False)
    
    bedmachine_file_gris = f"{ROOT_DIR}/data/bedmachine/BedMachineGreenland-v6-coarser_PS25.nc"
    bedmachine_gris = xr.open_dataset(bedmachine_file_gris)

    return {
        "root_dir": ROOT_DIR,
        "bedmachine": bedmachine,
        "pico_basins": pico_basins,
        "bedmachine_aligned": bedmachine_aligned,
        "bedmachine_aligned_surface": bedmachine_aligned_surface,
        "bedmachine_aligned_bed": bedmachine_aligned_bed,
        "schmidtko": schmidtko,
        "bedmachine_gris": bedmachine_gris,
    }



def load_and_create_masks(hpc):
    
    data = load_helper_data(hpc)
    if hpc == 'CINECA':
        ROOT_DIR = '/g100/home/userexternal/lroentge/'
    elif hpc == 'LEVANTE':
        ROOT_DIR = '/home/b/b383949'
    elif hpc == 'local':
        ROOT_DIR = '/dmidata/users/leonie/'
    # ------------------------------------------------------------------------------- AIS
    basins_ocean_ais_old = data["pico_basins"].basins.where(
        data["pico_basins"].y < 2.7*1e6).where(
        data["bedmachine_aligned"] < 1).where(
        np.abs(data["schmidtko"].theta_ocean).isel(time=0) >= 0
        )
    
    basin_sets_old = [
        [19, 1, 2],
        [5, 6, 7],
        [9],
        [10, 11, 12],
        [13, 14, 15, 16],
    ]
    
    basin_masks_ocean_ais_old = {
        i: xr.where(basins_ocean_ais_old.isin(basin_list), 1, np.nan).load()  
        for i, basin_list in enumerate(basin_sets_old)
    }
    
    new_basins_ocean_ais = data["pico_basins"].basins.where(
        data["pico_basins"].y < 2.4*1e6).where(
        data["pico_basins"].x < 2.85*1e6).where(
        data["pico_basins"].x > -2.7*1e6).where(
        data["pico_basins"].y > -2.4*1e6).where(
        data["bedmachine_aligned"] < 1).where(
        data["bedmachine_aligned_bed"] > -1500
        )

    basin_sets_new = [
        [19,1],
        [2,3],
        [5,6,7],
        [8,9],
        [11, 12], 
        [13,14,15],
    ]
    
    basin_masks_ocean_ais_new = {
        i: xr.where(new_basins_ocean_ais.isin(basin_list), 1, np.nan).load()  
        for i, basin_list in enumerate(basin_sets_new)
    }
    
    # open a basin map for AIS atm (Zwally)-----------------------------------------------------------
    basins_atm_ais = xr.open_dataset(ROOT_DIR + '/data/basins/antarctica/antarctic_atm_basins_on_grid.nc')
    basin_masks_atm_ais =  {
        i: xr.where(basins_atm_ais.basin.isin(basin_list), 1, np.nan).load() 
        for i, basin_list in enumerate([28,29,30])
    }
    
    # open a basin map for AIS special basins atm (Zwally)-----------------------------------------------------------
    basins_atm_spec_ais = xr.open_dataset(ROOT_DIR + '/data/basins/antarctica/antarctic_atm_specific_basins_on_grid.nc')
    basin_masks_atm_spec_ais =  {
        i: xr.where(basins_atm_spec_ais.basin.isin(basin_list), 1, np.nan).load() 
        for i, basin_list in enumerate([1,2,3,4,5,6,7])
    }

    # ------------------------------------------------------------------------------- GRIS

    # open a basin map for GrIS ocean (ISMIP6)-----------------------------------------------------------
    basins_ocean_gris = xr.open_dataset(ROOT_DIR + '/data/basins/greenland/greenland_ocean_basins_on_grid.nc')
    basin_masks_ocean_gris =  {
        i: xr.where(basins_ocean_gris.basin.isin(basin_list), 1, np.nan).load()  
        for i, basin_list in enumerate([0,1,2,3,4,5,6])
    }
    # open a basin map for GrIS atm (Mouginot)-----------------------------------------------------------
    basins_atm_gris = xr.open_dataset(ROOT_DIR + '/data/basins/greenland/greenland_atm_coastal_basins_on_grid.nc')
    basin_masks_atm_gris =  {
        i: xr.where(basins_atm_gris.basin.isin(basin_list), 1, np.nan).load()  
        for i, basin_list in enumerate([0,1,2,3,4,5,6,8])
    }

    return {
    "ais_ocean_old": basin_masks_ocean_ais_old,
    "ais_ocean_new":  basin_masks_ocean_ais_new,
    "ais_atm": basin_masks_atm_ais,
    "ais_atm_special": basin_masks_atm_spec_ais,
    "gris_ocean": basin_masks_ocean_gris,
    "gris_atm":  basin_masks_atm_gris,
    }


#------------------------------------------------------------------------------------------------------------
# Load timeseries data from the ESMs
#------------------------------------------------------------------------------------------------------------

def load_timeseries_by_basin(var, exp, region):
    """
    Load all files for a variable and experiment, organized by model and basin.
    Returns: {model: {basin_id: [DataArray, DataArray, ...]}}
    """

    FOLDER = "/home/b/b383949/basin_timeseries"
    try: #only works if on the local machine and then uses this as the input folder 
        FOLDER = "/dmidata/users/leonie/backup_analysis_dkrz"
        test = xr.open_dataset(f"{FOLDER}/thetao/up2p0/merged/ACCESS_depthrange_newbasin5_up2p0_SO_thetao_merged.nc")
    except:
        print("We are not on Leos local machine.")

    input_dir = Path(f"{FOLDER}/{var}/{exp}/merged/")
    model_data = {}

    # ([0-9]+(?:\.[0-9]+)?) → matches 123 or 123.45
    if var in ['pr', 'tas']:
        pattern = rf"(\w+)_{region}_lev([0-9]+(?:\.[0-9]+)?)_(special)?basin(\d+)_{exp}_.*_merged"
    elif var in ["siconc", "mlotst"]:
        pattern = rf"(\w+)_{region}_level_\d+_(new)?basin(\d+)_{exp}_.*_merged"
    else:
        pattern = rf"(\w+)_depthrange_(new)?basin(\d+)_{exp}_{region}_.*_merged"
        print(f'depth range {region}')


    for ncfile in input_dir.glob(f"*{exp}*.nc"):
        if f"_{region}_" not in ncfile.stem:
            continue
        #print(ncfile.stem, bool(re.match(pattern, ncfile.stem)))
        match = re.match(pattern, ncfile.stem)
        if not match:
            # atmosphere all
            print(f"Didn't match: {ncfile.stem}")
            print(pattern)
            #model = ncfile.stem.split('_')[0]
            #basin_id = 'all'
            continue
        else:

            if var in ["siconc", "mlotst"]:
                # pattern:
                # (\w+)_{region}_level_\d+_(new)?basin(\d+)_{exp}_.*_merged
                model = match.group(1)
                is_new = match.group(2) is not None
                basin_num = int(match.group(3))

                basin_id = f"newbasin{basin_num}" if is_new else f"basin{basin_num}"
            elif 'depth' in ncfile.stem:
                model = match.group(1)
                is_new = match.group(2) is not None
                basin_num = int(match.group(3))
                
                basin_id = f"newbasin{basin_num}" if is_new else f"basin{basin_num}"

            else:
                model = match.group(1)
                is_special = match.group(3) is not None
                basin_id = int(match.group(4))

                basin_id = f"{'special' if is_special else ''}basin{basin_id}"
            print(model, basin_id)
        # Open with forced cftime
        data = xr.open_dataset(ncfile, decode_times=True)
        
        # Keep only lev=0 if ocean variable
        if var == 'thetao' and 'lev' in data.dims:
            data = data.isel(lev=0)

        # Initialize nested structure
        model_data.setdefault(model, {}).setdefault(basin_id, []).append(data)

    return model_data


#------------------------------------------------------------------------------------------------------
# ESM analysis help
#-----------------------------------------------------------------------------------------------------

def yearly_mean_depth_range(model, basin_id, all_vars, variable):
    """
    Calculate yearly mean timeseries for a given model, basin for a depth range in the ocean of the atmosphere surface level
    Do that for all variables with concatenating time axes.
    """
    var_list = all_vars[variable][model][basin_id]
    
    data = []
    for da in var_list:
        data.append(da.groupby("time.year").mean())
    data_mean = xr.concat(data, dim="year").sortby('year')[variable]
    return data_mean

def calculate_anomaly(ds, var, baseline=None):
    """
    Calculate anomalies from a DataArray.
    """
    if baseline is None:
        baseline = ds.sel(year=slice(1850, 1880)).mean("year")
        print("NO PICONTROL")

    if var == "pr":
        return ds / baseline, baseline
    else:
        return ds - baseline, baseline

#------------------------------------------------------------------------------------------------------
# Plotting help
#-----------------------------------------------------------------------------------------------------
EXTENTS = {
    "gris": ((95, 225), (70, 200)),    # 130 x 130, was x 110-210, y 70-200
    "ais":  ((50, 270), (50, 270)),    # 220 x 220, was x 50-270,  y 60-260
}

def add_mask_inset(ax, region, helper_data, mask_da, index, size_in = 0.45, loc = "lower right", borderpad = 0.3, title=None):
    """
    ax: main axes in your loop
    mask_da: 2D mask DataArray (lat x lon) with values 0/1 or NaN/1
    """
    data = helper_data
    cmap = ListedColormap(["C1"])
    inset = inset_axes(ax, width=size_in, height=size_in,   # floats = inches
                       loc=loc, borderpad=borderpad)
    #inset = ax.inset_axes(position)   # x0, y0, width, height (axes coords)
    inset.set_xticks([])
    inset.set_yticks([])
    if region == "ais":
        mask_bed = data["bedmachine_aligned"]
       
        for i in range(len(mask_da)):
            mask_da_aligned = mask_da[i].interp(x=mask_bed["x"],y=mask_bed["y"],method="nearest")
            #inset.imshow(mask_da[i].where(mask_da[i] != 0)[::-1], origin="lower", cmap=cmap, alpha = 0.1)
            inset.imshow(mask_da_aligned.where(mask_da_aligned != 0)[::-1], origin="lower", cmap=cmap, alpha = 0.5)
            inset.contour(mask_bed[::-1],levels=[0.5],colors="darkgrey", linewidths = 0.1)
        mask_da_aligned_darker = mask_da[index].interp(x=mask_bed["x"],y=mask_bed["y"],method="nearest")
        inset.imshow(mask_da_aligned_darker.where(mask_da_aligned_darker != 0)[::-1], origin="lower", cmap=cmap)
    else:
        for i in range(len(mask_da)):
            inset.imshow(mask_da[i][::-1], origin="lower", cmap=cmap, alpha = 0.5)
        inset.imshow(mask_da[index][::-1], origin="lower", cmap=cmap)


    (x0, x1), (y0, y1) = EXTENTS[region]
    inset.set_xlim(x0, x1); inset.set_ylim(y0, y1)
    inset.set_aspect("equal", adjustable="box")
    

    if title is not None:
        inset.set_title(title, fontsize=5, pad=1)
    inset.set_aspect("equal", adjustable="box")



def add_both_masks_inset(ax, region, helper_data, mask_data, index_ocean, index_atm, position = [0,1,0.3,0.3], title=None):
    """
    ax: main axes in your loop
    mask_da: 2D mask DataArray (lat x lon) with values 0/1 or NaN/1
    """
    data = helper_data
    cmap = ListedColormap(["C1"])
    cmap_ocean = ListedColormap(["C0"])
    inset = ax.inset_axes(
        position,
        transform=ax.transAxes
    )
    #inset = ax.inset_axes(position)   # x0, y0, width, height (axes coords)
    inset.set_xticks([])
    inset.set_yticks([])

    masks_ocean = mask_data["ocean"]
    masks_atm = mask_data["atm"]

    if region == "ais":
        mask_bed = data["bedmachine_aligned"]
        
        for i in range(len(masks_ocean)):
            mask_da_aligned = masks_ocean[i].interp(x=mask_bed["x"],y=mask_bed["y"],method="nearest")
            #inset.imshow(mask_da[i].where(mask_da[i] != 0)[::-1], origin="lower", cmap=cmap, alpha = 0.1)
            inset.imshow(mask_da_aligned.where(mask_da_aligned != 0)[::-1], origin="lower", cmap=cmap_ocean, alpha = 0.5)
            inset.contour(mask_bed[::-1],levels=[0.5],colors="darkgrey", linewidths = 0.5)

        mask_da_aligned_darker = masks_ocean[index_ocean].interp(x=mask_bed["x"],y=mask_bed["y"],method="nearest")
        inset.imshow(mask_da_aligned_darker.where(mask_da_aligned_darker != 0)[::-1], origin="lower", cmap=cmap_ocean)

        for i in range(len(masks_atm)):
            mask_da_aligned = masks_atm[i].interp(x=mask_bed["x"],y=mask_bed["y"],method="nearest")
            #inset.imshow(mask_da[i].where(mask_da[i] != 0)[::-1], origin="lower", cmap=cmap, alpha = 0.1)
            inset.imshow(mask_da_aligned.where(mask_da_aligned != 0)[::-1], origin="lower", cmap=cmap, alpha = 0.5)
            inset.contour(mask_bed[::-1],levels=[0.5],colors="darkgrey", linewidths = 0.5)

        mask_da_aligned_darker = masks_atm[index_atm].interp(x=mask_bed["x"],y=mask_bed["y"],method="nearest")
        inset.imshow(mask_da_aligned_darker.where(mask_da_aligned_darker != 0)[::-1], origin="lower", cmap=cmap)

    else:
        mask_bed = data["bedmachine_gris"]
        for i in range(len(masks_ocean)):
            masks_ocean[i] = masks_ocean[i].where(mask_bed.mask == 0)
            
            inset.imshow(masks_ocean[i][::-1], origin="lower", cmap=cmap_ocean, alpha = 0.5)
        inset.imshow(masks_ocean[index_ocean][::-1], origin="lower", cmap=cmap_ocean)

        for i in range(len(masks_atm)):
            inset.imshow(masks_atm[i][::-1], origin="lower", cmap=cmap, alpha = 0.5)
        inset.imshow(masks_atm[index_atm][::-1], origin="lower", cmap=cmap)


    if region == 'gris':
        inset.set_xlim([110,210])
        inset.set_ylim([70,200])
    elif region == "ais":
        inset.set_xlim([50, 270])
        inset.set_ylim([60,260])

    if title is not None:
        inset.set_title(title, fontsize=6, pad=1)

