# Burst Reporting with R, Quarto, and Typst

An example of a burst reporting application that generates automated monthly sales reports for retail stores using R, Quarto, and Typst. This project demonstrates how to efficiently produce hundreds of personalized PDF reports from a single template.

## Overview

This project implements a **burst reporting** solution that:

-   Generates individual monthly sales reports for each store in the Contoso sales dataset.
-   Produces professional, corporate-styled PDF reports with dynamic content.
-   Includes visualizations and tables via `{ggplot2}` and \`{gt}\`, respectively.
-   Supports both sequential and parallel processing for optimal performance.
-   Uses modern literate programming tools Quarto and Typst.

## What is Burst Reporting?

Burst reporting is the automated generation of multiple personalized reports from a single template. Instead of creating one giant report, the system produces individual reports tailored to each store, time period, or business unit. This is essential for enterprises that need to distribute customized reports to multiple stakeholders.

## Project Structure

```         
burst-reporting/
  burst-report.R              # Main burst reporting script
  sales-report.qmd            # Quarto document template
  sales-report-template.typ   # Typst template for styling
  README.md                   # This file
```

## Prerequisites

### Required Software

-   **R** (\>= 4.0.0)
-   **Quarto** (\>= 1.3)
-   **Typst** (automatically installed with Quarto)

### Required R Packages

-   `{contoso}`

-   `{dplyr}`

-   `{tidyr}`

-   `{ggplot2}`

-   `{gt}`

-   `{scales}`

-   `{lubridate}`

-   `{quarto}`

-   `{purrr}`

-   `{svglite}`

-   `{mirai}`

## Features

### Report Contents

Each generated report includes:

1.  **Executive Summary**
    -   KPI dashboard with month-over-month changes
    -   Total revenue, gross margin, order count, and average order value
    -   Key performance highlights
2.  **Sales Performance**
    -   Daily revenue trend chart
    -   Peak sales day analysis
    -   Category performance breakdown
3.  **Product Analysis**
    -   Top 10 products by revenue
    -   Category summary with margins
    -   Unit sales and revenue percentages
4.  **Insights & Recommendations**
    -   Automated insights based on data patterns
    -   Actionable recommendations for store managers

### Report Design

-   Modern corporate styling with professional color palette
-   Consistent header/footer with branding
-   Responsive tables and charts
-   Clean typography using Computer Modern font

## Usage

### Basic Usage

Run the burst reporting script to generate reports for all stores with sufficient data:

``` bash
Rscript burst-report.R
```

### Configuration Options

Edit the configuration section in `burst-report.R`:

``` r
# Configuration
OUTPUT_DIR <- "reports"           # Output directory
MIN_ORDERS <- 10                  # Minimum orders to generate report
PARALLEL <- FALSE                 # Enable parallel processing
NUM_WORKERS <- 6                  # Number of parallel workers
TEST_MODE <- FALSE                # Test mode (limited reports)
TEST_LIMIT <- 3                   # Number of reports in test mode
```

### Test Mode

For testing, enable test mode to generate only a few reports:

``` r
TEST_MODE <- TRUE
TEST_LIMIT <- 3
```

### Parallel Processing

For faster processing of large report batches:

``` r
PARALLEL <- TRUE
NUM_WORKERS <- 6  # Adjust based on your CPU cores
```

## Output

### Generated Reports

Reports are saved as PDF files in the `reports/` directory with the naming convention:

```         
store_XXXXXX_YYYY-MM.pdf
```

Example: `store_999999_2024-03.pdf`

### Processing Log

Each run generates a timestamped log file:

```         
reports/burst-report-log_YYYYMMDD_HHMMSS.txt
```

### Summary Statistics

After completion, the script displays:

-   Total reports attempted
-   Success/failure counts
-   Success rate percentage
-   Total processing time
-   Average time per report
-   Average and total file sizes

Example output:

```         
=======================================================
  BURST REPORT SUMMARY
=======================================================
Total Reports Attempted: 36
Successfully Generated:  36
Failed:                  0
Success Rate:            100.0%
Total Time:              3.2 minutes
Average Time per Report: 5.3 seconds
Average File Size:       156.7 KB
Total Output Size:       5.5 MB

Reports Location: reports/
Log File: reports/burst-report-log_20251130_142659.txt
=======================================================
```

## How It Works

1.  **Data Preparation**: The script loads sales data from the `{contoso}` package and identifies all store-month combinations with sufficient data (\>= 10 orders by default).

2.  **Report Generation**: For each store-month combination:

    -   Creates a temporary directory to avoid rendering conflicts
    -   Copies the Quarto template and Typst template
    -   Renders the report with parameterized values (store ID, year, month)
    -   Moves the generated PDF to the output directory
    -   Cleans up temporary files

3.  **Processing**: Reports can be generated sequentially or in parallel using the `{mirai}` package for distributed computing.

4.  **Logging**: All operations are logged with timestamps for troubleshooting and audit purposes.

## Customization

### Modifying the Report Template

Edit `sales-report.qmd` to:

-   Add or remove sections
-   Change visualizations
-   Modify calculations
-   Adjust text and narratives

### Updating the Design

Edit `sales-report-template.typ` to:

-   Change colors and fonts
-   Modify header/footer layout
-   Adjust spacing and margins
-   Update branding elements

### Filtering Data

Modify the data preparation section in `burst-report.R` to:

-   Change the minimum order threshold
-   Filter by specific stores or date ranges
-   Add additional data quality checks

## Performance Considerations

-   **Sequential Mode**: \~3 seconds per report.
-   **Parallel Mode (6 workers)**: \~1.4 seconds per report.

Parallel processing can reduce total time by as much as \~4.5x.

## Data Source

This project uses the `{contoso}` R package, which provides:

-   **Sales data**: Transaction-level sales records
-   **Store data**: Store information and locations
-   **Product data**: Product catalog with categories

### Debug Mode

To see detailed rendering output, set `quiet = FALSE` in the `quarto_render()` call in `burst-report.R`:

``` r
quarto_render(
  input = file.path(temp_dir, "sales-report.qmd"),
  output_file = output_file,
  output_format = "typst",
  execute_params = list(...),
  quiet = FALSE  # Show detailed output
)
```

## License

This project is provided as an example for educational and demonstration purposes.