#!/usr/bin/env bash
# ============================================================
# 00.00 - testing the Klone settings, availability & resource
# Copy code directly into terminal w/o the hastags
# ============================================================

#login
# ssh mantegna@klone.hyak.uw.edu

# Check availability: hostname
# echo "$USER"
# pwd
# hyakalloc
# hyakstorage

# this confirms the available partitions, resources, and time limits
# sinfo -o "%P %a %l %D %c %m"

# request an interactive compound node
# srun -A srlab \
#     -p compute \
#     --ntasks=1 \
#     --cpus-per-task=2 \
#     --mem=8G \
#     --time=00:30:00 \
#     --pty bash

# after allocation
# hostname
# echo "$SLURM_JOB_ID"
# apptainer --version

# After this, exit and prep slurm scripts; if unsure add hostname command to verify
# home directory will have my scripts, slurm script, containers, metadata, and submits

# computing node (/gscratch) will have everything else
# building my container will have to be done again, I can try the env I already have, but it has to be confirmed

# actually running shit... do these one at a time- not as a batch
# ./submit.sh build
# ./submit.sh environment
# ./submit.sh reference
# ./submit.sh index
# ./submit.sh smoke













