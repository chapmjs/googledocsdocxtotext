# Document Converter: Google Docs and Word files to single text file
# GitHub-safe version with configurable paths
#
# Usage: Copy config.R.example to config.R and set your paths there
# config.R is git-ignored to keep your personal paths private

# Required libraries
library(officer)      # For reading .docx files
library(googledrive)  # For downloading Google Docs
library(here)         # For file path management
library(fs)           # For file system operations
library(purrr)        # For functional programming
library(readr)        # For reading/writing text files

# Load configuration (create config.R from config.R.example)
if (file.exists("config.R")) {
  source("config.R")
} else {
  stop("Please create config.R from config.R.example and set your paths")
}

# Function to authenticate with Google Drive (run once)
authenticate_google <- function() {
  # This will open a browser window for authentication
  googledrive::drive_auth()
  cat("Google Drive authentication complete.\n")
}

# Function to download Google Docs as .docx files
download_google_docs <- function(folder_path, temp_dir = "temp_downloads") {
  # Create temporary directory
  if (!dir.exists(temp_dir)) {
    dir.create(temp_dir, recursive = TRUE)
  }
  
  # Find all Google Docs in the folder structure
  all_files <- drive_find(type = "document")
  
  downloaded_files <- c()
  
  for (i in 1:nrow(all_files)) {
    file_info <- all_files[i, ]
    
    # Download as .docx
    temp_file <- file.path(temp_dir, paste0(file_info$name, ".docx"))
    
    tryCatch({
      drive_download(file_info, path = temp_file, type = "docx", overwrite = TRUE)
      downloaded_files <- c(downloaded_files, temp_file)
      cat("Downloaded:", file_info$name, "\n")
    }, error = function(e) {
      cat("Error downloading", file_info$name, ":", e$message, "\n")
    })
  }
  
  return(downloaded_files)
}

# Function to extract text from a single .docx file
extract_docx_text <- function(file_path) {
  tryCatch({
    doc <- read_docx(file_path)
    text_content <- docx_summary(doc)
    
    # Extract only paragraph text
    paragraphs <- text_content[text_content$content_type == "paragraph", ]
    text <- paste(paragraphs$text, collapse = "\n")
    
    # Add filename as header
    filename <- tools::file_path_sans_ext(basename(file_path))
    header <- paste("\n", paste(rep("=", 50), collapse = ""), "\n")
    header <- paste0(header, "FILE: ", filename, "\n")
    header <- paste0(header, paste(rep("=", 50), collapse = ""), "\n\n")
    
    return(paste0(header, text, "\n"))
    
  }, error = function(e) {
    cat("Error reading", file_path, ":", e$message, "\n")
    return(paste0("\n=== ERROR READING FILE: ", basename(file_path), " ===\n"))
  })
}

# Function to process all .docx files in a directory structure
process_all_docx <- function(root_folder) {
  # Find all .docx files recursively
  docx_files <- list.files(root_folder, 
                          pattern = "\\.docx$", 
                          full.names = TRUE, 
                          recursive = TRUE,
                          ignore.case = TRUE)
  
  cat("Found", length(docx_files), ".docx files\n")
  
  if (length(docx_files) == 0) {
    stop("No .docx files found in the specified directory.")
  }
  
  # Extract text from each file
  all_text <- map_chr(docx_files, extract_docx_text)
  
  return(paste(all_text, collapse = "\n"))
}

# Main function to convert all documents
convert_documents_to_text <- function(folder_path = NULL, 
                                    output_file = NULL,
                                    include_google_docs = TRUE,
                                    temp_dir = "temp_google_docs") {
  
  # Use config values if not provided
  if (is.null(folder_path)) folder_path <- CONFIG_FOLDER_PATH
  if (is.null(output_file)) output_file <- CONFIG_OUTPUT_FILE
  
  cat("Starting document conversion process...\n")
  cat("Source folder:", folder_path, "\n")
  cat("Output file:", output_file, "\n")
  
  combined_text <- ""
  
  # Process Google Docs if requested
  if (include_google_docs) {
    cat("\n--- Processing Google Docs ---\n")
    
    # Check if authenticated
    tryCatch({
      drive_user()
    }, error = function(e) {
      cat("Google Drive authentication required. Running authentication...\n")
      authenticate_google()
    })
    
    # Download Google Docs
    google_files <- download_google_docs(folder_path, temp_dir)
    
    if (length(google_files) > 0) {
      google_text <- map_chr(google_files, extract_docx_text)
      combined_text <- paste(combined_text, paste(google_text, collapse = "\n"), sep = "\n")
      
      # Clean up temporary files
      unlink(temp_dir, recursive = TRUE)
    }
  }
  
  # Process local .docx files
  cat("\n--- Processing local .docx files ---\n")
  local_text <- process_all_docx(folder_path)
  combined_text <- paste(combined_text, local_text, sep = "\n")
  
  # Add metadata header (without revealing personal paths)
  timestamp <- Sys.time()
  header <- paste0("COMBINED JOURNAL TEXT FILE\n")
  header <- paste0(header, "Generated on: ", timestamp, "\n")
  header <- paste0(header, "Source: [CONFIGURED_PATH]\n")  # Don't reveal actual path
  header <- paste0(header, paste(rep("=", 80), collapse = ""), "\n\n")
  
  final_text <- paste0(header, combined_text)
  
  # Write to output file
  write_file(final_text, output_file)
  
  cat("\n--- Conversion Complete ---\n")
  cat("Output saved to:", output_file, "\n")
  cat("Total characters:", nchar(final_text), "\n")
  
  return(output_file)
}

# Simplified function for local files only
convert_local_docx_only <- function(folder_path = NULL, output_file = NULL) {
  
  # Use config values if not provided
  if (is.null(folder_path)) folder_path <- CONFIG_FOLDER_PATH
  if (is.null(output_file)) output_file <- paste0(tools::file_path_sans_ext(CONFIG_OUTPUT_FILE), "_local.txt")
  
  cat("Processing local .docx files only...\n")
  cat("Source folder:", folder_path, "\n")
  
  # Find all .docx files
  docx_files <- list.files(folder_path, 
                          pattern = "\\.docx$", 
                          full.names = TRUE, 
                          recursive = TRUE,
                          ignore.case = TRUE)
  
  cat("Found", length(docx_files), ".docx files\n")
  
  if (length(docx_files) == 0) {
    stop("No .docx files found in the specified directory.")
  }
  
  # Extract and combine text
  all_text <- map_chr(docx_files, extract_docx_text)
  combined_text <- paste(all_text, collapse = "\n")
  
  # Add header (without revealing personal path)
  header <- paste0("COMBINED LOCAL DOCX FILES\n")
  header <- paste0(header, "Generated on: ", Sys.time(), "\n")
  header <- paste0(header, "Source: [CONFIGURED_PATH]\n")
  header <- paste0(header, paste(rep("=", 80), collapse = ""), "\n\n")
  
  final_text <- paste0(header, combined_text)
  
  # Save to file
  write_file(final_text, output_file)
  
  cat("Conversion complete! Output saved to:", output_file, "\n")
  return(output_file)
}

# Convenience functions using config
run_full_conversion <- function() {
  convert_documents_to_text()
}

run_local_only <- function() {
  convert_local_docx_only()
}
