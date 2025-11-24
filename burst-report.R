#!/usr/bin/env Rscript
# Burst Reporting Script for Contoso Sales Reports
# Generates monthly sales reports for all stores with available data

# Load required libraries ----
library(contoso)
library(dplyr)
library(lubridate)
library(quarto)
library(mirai)

# Configuration ----
OUTPUT_DIR <- "reports"
MIN_ORDERS <- 10 # Minimum orders required to generate a report
PARALLEL <- TRUE # Set to TRUE to enable parallel processing (requires mirai)
NUM_WORKERS <- 6 # Number of parallel workers
TEST_MODE <- FALSE # Set to TRUE to generate only first 3 reports for testing
TEST_LIMIT <- 3 # Number of reports to generate in test mode

# Setup ----
cat("=======================================================\n")
cat("  CONTOSO BURST REPORTING SYSTEM\n")
cat("=======================================================\n")
if (PARALLEL) {
  cat(sprintf("  Mode: PARALLEL (%d workers)\n", NUM_WORKERS))
} else {
  cat("  Mode: SEQUENTIAL\n")
}
cat("=======================================================\n\n")

# Create output directory
if (!dir.exists(OUTPUT_DIR)) {
  dir.create(OUTPUT_DIR, recursive = TRUE)
  cat(sprintf("Created output directory: %s\n", OUTPUT_DIR))
}

# Initialize logging
log_file <- file.path(
  OUTPUT_DIR,
  sprintf("burst-report-log_%s.txt", format(Sys.time(), "%Y%m%d_%H%M%S"))
)
log_conn <- file(log_file, open = "wt")

log_msg <- function(msg, level = "INFO") {
  timestamp <- format(Sys.time(), "%Y-%m-%d %H:%M:%S")
  log_line <- sprintf("[%s] %s: %s", timestamp, level, msg)
  cat(log_line, "\n", file = log_conn)
  cat(log_line, "\n")
}

log_msg("Starting burst report generation")

# Data Preparation ----
log_msg("Loading sales data from contoso package")

# Get all store/month combinations with sufficient data
store_months <- sales %>%
  mutate(
    year = year(order_date),
    month = month(order_date)
  ) %>%
  group_by(store_key, year, month) %>%
  summarise(
    order_count = n_distinct(order_key),
    revenue = sum(net_revenue, na.rm = TRUE),
    .groups = "drop"
  ) %>%
  filter(order_count >= MIN_ORDERS) %>%
  arrange(store_key, year, month)

log_msg(sprintf(
  "Found %d store-month combinations with >= %d orders",
  nrow(store_months),
  MIN_ORDERS
))

# Get store information for reporting
store_info <- store %>%
  select(store_key, description, country_name, state) %>%
  distinct()

store_months <- store_months %>%
  inner_join(store_info, by = "store_key")

# Apply test mode filter if enabled
if (TEST_MODE) {
  log_msg(sprintf("TEST MODE: Limiting to first %d reports", TEST_LIMIT))
  store_months <- store_months %>% head(TEST_LIMIT)
}

# Report Generation Function ----
generate_report <- function(
  store_key,
  year,
  month,
  store_name,
  row_num,
  total_rows
) {
  # Create unique temporary directory for this render to avoid conflicts
  temp_dir <- tempfile(
    pattern = sprintf("quarto_%06d_%04d%02d_", store_key, year, month)
  )
  dir.create(temp_dir, recursive = TRUE)

  tryCatch(
    {
      # Format output filename
      output_file <- sprintf("store_%06d_%04d-%02d.pdf", store_key, year, month)
      output_path <- file.path(OUTPUT_DIR, output_file)

      # Progress indicator
      pct_complete <- round((row_num / total_rows) * 100, 1)
      cat(sprintf(
        "\n[%d/%d] (%s%%) Processing: %s | %s %d\n",
        row_num,
        total_rows,
        pct_complete,
        store_name,
        month.name[month],
        year
      ))

      # Copy Quarto template to temp directory
      file.copy("sales-report.qmd", file.path(temp_dir, "sales-report.qmd"))

      # Copy Typst template if it exists
      if (file.exists("sales-report-template.typ")) {
        file.copy(
          "sales-report-template.typ",
          file.path(temp_dir, "sales-report-template.typ")
        )
      }

      old_work_dir <- getwd()
      setwd(temp_dir)

      # Render the report in isolated temp directory
      temp_output <- file.path(temp_dir, output_file)
      quarto_render(
        input = file.path(temp_dir, "sales-report.qmd"),
        output_file = output_file,
        output_format = "typst",
        execute_params = list(
          store_key = store_key,
          year = year,
          month = month
        ),
        quiet = TRUE
      )

      setwd(old_work_dir)

      # Move rendered file to final location
      if (file.exists(temp_output)) {
        file.copy(temp_output, output_path, overwrite = TRUE)
      }

      # Clean up temp directory
      unlink(temp_dir, recursive = TRUE)

      # Get file size
      if (file.exists(output_path)) {
        file_size <- file.info(output_path)$size
        file_size_kb <- round(file_size / 1024, 1)

        #log_msg(sprintf("SUCCESS: %s (%s KB)", output_file, file_size_kb))

        return(list(
          success = TRUE,
          store_key = store_key,
          year = year,
          month = month,
          output_file = output_file,
          file_size_kb = file_size_kb
        ))
      } else {
        # log_msg(
        #   sprintf("ERROR: Output file not found: %s", output_file),
        #   "ERROR"
        # )
        return(list(
          success = FALSE,
          store_key = store_key,
          year = year,
          month = month
        ))
      }
    },
    error = function(e) {
      # Clean up temp directory on error
      if (dir.exists(temp_dir)) {
        unlink(temp_dir, recursive = TRUE)
      }

      error_msg <- sprintf(
        "Failed for store %d (%d-%02d): %s",
        store_key,
        year,
        month,
        e$message
      )
      #log_msg(error_msg, "ERROR")
      return(list(
        success = FALSE,
        store_key = store_key,
        year = year,
        month = month,
        error = e$message
      ))
    }
  )
}

# Main Processing Loop ----
log_msg("Beginning report generation")
start_time <- Sys.time()

results <- list()

if (PARALLEL) {
  log_msg(sprintf("Starting parallel processing with %d workers", NUM_WORKERS))

  # Start mirai daemons
  daemons(NUM_WORKERS, dispatcher = TRUE)

  # Store current working directory to pass to workers
  work_dir <- getwd()

  # Create mirai tasks for each report
  mirai_tasks <- list()

  for (i in seq_len(nrow(store_months))) {
    row <- store_months[i, ]

    # Launch async task with mirai
    mirai_tasks[[i]] <- mirai(
      {
        # Set working directory to match main process
        setwd(work_dir)

        # Load required libraries in each worker
        library(dplyr)
        library(lubridate)
        library(quarto)

        generate_report(
          store_key = store_key,
          year = year,
          month = month,
          store_name = store_name,
          row_num = row_num,
          total_rows = total_rows
        )
      },
      store_key = row$store_key,
      year = row$year,
      month = row$month,
      store_name = row$description,
      row_num = i,
      total_rows = nrow(store_months),
      generate_report = generate_report,
      OUTPUT_DIR = OUTPUT_DIR,
      work_dir = work_dir
    )
  }

  # Collect results as they complete
  log_msg("Collecting results from parallel workers")
  for (i in seq_along(mirai_tasks)) {
    results[[i]] <- mirai_tasks[[i]][] # Blocking call to get result
  }

  # Stop mirai daemons
  daemons(0)
  log_msg("Parallel processing complete")
} else {
  log_msg("Running in sequential mode")

  for (i in seq_len(nrow(store_months))) {
    row <- store_months[i, ]

    result <- generate_report(
      store_key = row$store_key,
      year = row$year,
      month = row$month,
      store_name = row$description,
      row_num = i,
      total_rows = nrow(store_months)
    )

    results[[i]] <- result
  }
}

# Summary Statistics ----
end_time <- Sys.time()
elapsed_time <- difftime(end_time, start_time, units = "mins")

results_df <- bind_rows(results)
success_count <- sum(results_df$success)
failure_count <- sum(!results_df$success)

cat("\n=======================================================\n")
cat("  BURST REPORT SUMMARY\n")
cat("=======================================================\n")
cat(sprintf("Total Reports Attempted: %d\n", nrow(store_months)))
cat(sprintf("Successfully Generated:  %d\n", success_count))
cat(sprintf("Failed:                  %d\n", failure_count))
cat(sprintf(
  "Success Rate:            %.1f%%\n",
  (success_count / nrow(store_months)) * 100
))
cat(sprintf(
  "Total Time:              %.1f minutes\n",
  as.numeric(elapsed_time)
))
cat(sprintf(
  "Average Time per Report: %.1f seconds\n",
  as.numeric(elapsed_time * 60) / nrow(store_months)
))

if (success_count > 0) {
  avg_size <- mean(results_df$file_size_kb[results_df$success], na.rm = TRUE)
  total_size <- sum(results_df$file_size_kb[results_df$success], na.rm = TRUE)
  cat(sprintf("Average File Size:       %.1f KB\n", avg_size))
  cat(sprintf("Total Output Size:       %.1f MB\n", total_size / 1024))
}

cat(sprintf("\nReports Location: %s/\n", OUTPUT_DIR))
cat(sprintf("Log File: %s\n", log_file))
cat("=======================================================\n\n")

log_msg(sprintf(
  "Burst report generation complete: %d success, %d failed",
  success_count,
  failure_count
))

# Close log file
close(log_conn)

# Exit with appropriate status
if (failure_count > 0) {
  quit(status = 1)
} else {
  quit(status = 0)
}
