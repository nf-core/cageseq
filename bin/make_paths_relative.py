#!/usr/bin/env python3
"""Rewrite a CAGEr sample list so that it names its files without their directories.

Used by the RELATIVISATION step of a cageronly run: CAGEr reads the copies of the bigWig or BAM
files that Nextflow stages into the task directory, so the list it is given must hold file names
only. The list is a plain comma-separated file in one of two layouts, and the output keeps the
layout of the input:

    id,single_end,path1,path2,new_name    two bigWig files per sample
    id,single_end,path,new_name           one BAM file per sample

Writes sample_list_relativepath.csv in the current directory.
"""
import argparse
import os

parser = argparse.ArgumentParser()
parser.add_argument("-f", "--filepath", type=str, help="Path to the sample list with the full paths of the files")
args = parser.parse_args()

with open(args.filepath, "r", encoding="utf-8") as filein:
    lines = [line.rstrip("\n") for line in filein if line.strip()]

header = lines[0].split(",")
# the layout of the list has been checked at the start of the run (validateCagerSampleList)
path_columns = ["path1", "path2"] if "path1" in header and "path2" in header else ["path"]

with open("sample_list_relativepath.csv", "w+", encoding="utf-8") as outfile:
    outfile.write(",".join(["id", "single_end"] + path_columns + ["new_name"]) + "\n")
    for line in lines[1:]:
        row = dict(zip(header, line.split(",")))
        basenames = [os.path.basename(row[column]) for column in path_columns]
        outfile.write(",".join([row["id"], row["single_end"]] + basenames + [row["new_name"]]) + "\n")
