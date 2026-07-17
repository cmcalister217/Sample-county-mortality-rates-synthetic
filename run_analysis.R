# Run the complete county mortality-rate workflow from the repository root.

required_packages <- c(
  "dplyr", "tidyr", "readr", "stringr", "ggplot2", "purrr"
)

missing_packages <- setdiff(required_packages, rownames(installed.packages()))

if (length(missing_packages) > 0) {
  stop(
    "Install required packages before running the analysis: ",
    paste(missing_packages, collapse = ", "),
    call. = FALSE
  )
}

if (!dir.exists("R") || !file.exists("README.md")) {
  stop("Run this script from the repository root.", call. = FALSE)
}

suppressPackageStartupMessages({
  library(dplyr)
  library(tidyr)
  library(readr)
  library(stringr)
  library(ggplot2)
  library(purrr)
})

options(scipen = 999)

source("R/functions.R")
source("R/01_prepare_data.R")
source("R/02_calculate_rates.R")
source("R/03_create_outputs.R")

writeLines(
  capture.output(sessionInfo()),
  con = "output/session-info.txt"
)

message("Analysis complete. Review the output/ directory.")
