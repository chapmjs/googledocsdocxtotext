# Alternative Document Converter without officer package
# Uses system tools and other R packages

# Required libraries (more commonly available)
library(googledrive)  # For downloading Google Docs
library(here)         # For file path management
library(fs)           # For file system operations
library(purrr)        # For functional programming
library(readr)        # For reading/writing text files

# Load configuration
if (file.exists("config.R")) {
  source("config.R")
} else {
  stop("Please create config.R from config.R.example and set your paths")
}

# Function to authenticate with Google Drive
authenticate_google <- function() {
  googledrive::drive_auth()
  cat("Google Drive authentication complete.\n")
}

# Function to convert docx to text using system tools
extract_docx_text_system <- function(file_path) {
  tryCatch({
    # Check if pandoc is available (common on Ubuntu servers)
    pandoc_available <- system("which pandoc", ignore.stdout = TRUE) == 0
    
    if (pandoc_available) {
      # Use pandoc to convert docx to text
      temp_txt <- tempfile(fileext = ".txt")
      cmd <- paste("pandoc", shQuote(file_path), "-t plain -o", shQuote(temp_txt))
      result <- system(cmd, ignore.stdout = TRUE)
      
      if (result == 0 && file.exists(temp_txt)) {
        text <- read_file(temp_txt)
        unlink(temp_txt)
      } else {
        text <- paste("Error: Could not convert", basename(file_path))
      }
    } else {
      # Fallback: try unzip and extract (basic approach)
      text <- extract_docx_basic(file_path)
    }
    
    # Add filename header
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

# Basic docx extraction (fallback method)
extract_docx_basic <- function(file_path) {
  tryCatch({
    # Create temp directory
    temp_dir <- tempdir()
    temp_extract <- file.path(temp_dir, "docx_extract")
    
    # Unzip the docx file
    unzip(file_path, exdir = temp_extract)
    
    # Try to read document.xml
    doc_xml_path <- file.path(temp_extract, "word", "document.xml")
    
    if (file.exists(doc_xml_path)) {
      # Read the XML and try to extract text (very basic)
      xml_content <- read_file(doc_xml_path)
      
      # Basic text extraction (remove XML tags)
      text <- gsub("<[^>]*>", " ", xml_content)
      text <- gsub("\\s+", " ", text)  # Clean up whitespace
      text <- trimws(text)
      
      # Clean up temp files
      unlink(temp_extract, recursive = TRUE)
      
      return(text)
    } else {
      return("Could not extract text from this .docx file")
    }
    
  }, error = function(e) {
    return(paste("Error extracting from", basename(file_path), ":", e$message))
  })
}

# Function to download Google Docs as .docx files
download_google_docs <- function(folder_path, temp_dir = "temp_downloads") {
  if (!dir.exists(temp_dir)) {
    dir.create(temp_dir, recursive = TRUE)
  }
  
  all_files <- drive_find(type = "document")
  downloaded_files <- c()
  
  for (i in 1:nrow(all_files)) {
    file_info <- all_files[i, ]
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

# Function to process all .docx files
process_all_docx <- function(root_folder) {
  docx_files <- list.files(root_folder, 
                           pattern = "\\.docx$", 
                           full.names = TRUE, 
                           recursive = TRUE,
                           ignore.case = TRUE)
  
  cat("Found", length(docx_files), ".docx files\n")
  
  if (length(docx_files) == 0) {
    stop("No .docx files found in the specified directory.")
  }
  
  # Check if pandoc is available
  pandoc_available <- system("which pandoc", ignore.stdout = TRUE) == 0
  
  if (pandoc_available) {
    cat("Using pandoc for document conversion\n")
  } else {
    cat("Pandoc not found, using basic extraction method\n")
  }
  
  all_text <- map_chr(docx_files, extract_docx_text_system)
  return(paste(all_text, collapse = "\n"))
}

# Main conversion function
convert_documents_to_text <- function(folder_path = NULL, 
                                      output_file = NULL,
                                      include_google_docs = TRUE,
                                      temp_dir = "temp_google_docs") {
  
  if (is.null(folder_path)) folder_path <- CONFIG_FOLDER_PATH
  if (is.null(output_file)) output_file <- CONFIG_OUTPUT_FILE
  
  cat("Starting document conversion process...\n")
  cat("Source folder:", folder_path, "\n")
  cat("Output file:", output_file, "\n")
  
  combined_text <- ""
  
  # Process Google Docs if requested
  if (include_google_docs) {
    cat("\n--- Processing Google Docs ---\n")
    
    tryCatch({
      drive_user()
    }, error = function(e) {
      cat("Google Drive authentication required. Running authentication...\n")
      authenticate_google()
    })
    
    google_files <- download_google_docs(folder_path, temp_dir)
    
    if (length(google_files) > 0) {
      google_text <- map_chr(google_files, extract_docx_text_system)
      combined_text <- paste(combined_text, paste(google_text, collapse = "\n"), sep = "\n")
      unlink(temp_dir, recursive = TRUE)
    }
  }
  
  # Process local .docx files
  cat("\n--- Processing local .docx files ---\n")
  local_text <- process_all_docx(folder_path)
  combined_text <- paste(combined_text, local_text, sep = "\n")
  
  # Add header
  timestamp <- Sys.time()
  header <- paste0("COMBINED JOURNAL TEXT FILE\n")
  header <- paste0(header, "Generated on: ", timestamp, "\n")
  header <- paste0(header, "Source: [CONFIGURED_PATH]\n")
  header <- paste0(header, paste(rep("=", 80), collapse = ""), "\n\n")
  
  final_text <- paste0(header, combined_text)
  
  # Write output
  write_file(final_text, output_file)
  
  cat("\n--- Conversion Complete ---\n")
  cat("Output saved to:", output_file, "\n")
  cat("Total characters:", nchar(final_text), "\n")
  
  return(output_file)
}

# Simplified local-only function
convert_local_docx_only <- function(folder_path = NULL, output_file = NULL) {
  if (is.null(folder_path)) folder_path <- CONFIG_FOLDER_PATH
  if (is.null(output_file)) output_file <- paste0(tools::file_path_sans_ext(CONFIG_OUTPUT_FILE), "_local.txt")
  
  cat("Processing local .docx files only...\n")
  
  docx_files <- list.files(folder_path, 
                           pattern = "\\.docx$", 
                           full.names = TRUE, 
                           recursive = TRUE,
                           ignore.case = TRUE)
  
  cat("Found", length(docx_files), ".docx files\n")
  
  if (length(docx_files) == 0) {
    stop("No .docx files found in the specified directory.")
  }
  
  all_text <- map_chr(docx_files, extract_docx_text_system)
  combined_text <- paste(all_text, collapse = "\n")
  
  header <- paste0("COMBINED LOCAL DOCX FILES\n")
  header <- paste0(header, "Generated on: ", Sys.time(), "\n")
  header <- paste0(header, "Source: [CONFIGURED_PATH]\n")
  header <- paste0(header, paste(rep("=", 80), collapse = ""), "\n\n")
  
  final_text <- paste0(header, combined_text)
  write_file(final_text, output_file)
  
  cat("Conversion complete! Output saved to:", output_file, "\n")
  return(output_file)
}

# Convenience functions
run_full_conversion <- function() {
  convert_documents_to_text()
}

run_local_only <- function() {
  convert_local_docx_only()
}