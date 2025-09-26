library(shiny)
library(bslib)
library(DT)
library(officer)
library(readtext)
library(stringr)
library(fs)

# Function to convert documents to text
convert_docs_to_text <- function(input_folder, output_file = NULL) {
  
  # Find all supported document files recursively
  doc_files <- list.files(
    input_folder,
    pattern = "\\.(docx?|gdoc)$",
    recursive = TRUE,
    full.names = TRUE,
    ignore.case = TRUE
  )
  
  if (length(doc_files) == 0) {
    return(list(success = FALSE, message = "No document files found in the specified folder."))
  }
  
  all_text <- character()
  processed_files <- character()
  failed_files <- character()
  
  for (file in doc_files) {
    tryCatch({
      file_text <- ""
      
      # Handle different file types
      if (grepl("\\.docx?$", file, ignore.case = TRUE)) {
        # Word document
        doc <- read_docx(file)
        file_text <- docx_summary(doc)$text
        file_text <- paste(file_text[!is.na(file_text)], collapse = "\n")
      } else if (grepl("\\.gdoc$", file, ignore.case = TRUE)) {
        # Google Doc (try to read as text)
        file_text <- readLines(file, warn = FALSE)
        file_text <- paste(file_text, collapse = "\n")
      }
      
      # Add file separator and content
      if (nchar(file_text) > 0) {
        separator <- paste0("\n", "="*50, "\n")
        separator <- paste0(separator, "FILE: ", basename(file), "\n")
        separator <- paste0(separator, "PATH: ", file, "\n")
        separator <- paste0(separator, "="*50, "\n\n")
        
        all_text <- c(all_text, separator, file_text, "\n\n")
        processed_files <- c(processed_files, file)
      }
      
    }, error = function(e) {
      failed_files <<- c(failed_files, file)
    })
  }
  
  # Combine all text
  final_text <- paste(all_text, collapse = "")
  
  # Create output filename if not provided
  if (is.null(output_file)) {
    timestamp <- format(Sys.time(), "%Y%m%d_%H%M%S")
    output_file <- paste0("combined_documents_", timestamp, ".txt")
  }
  
  # Write to temporary file for download
  temp_file <- tempfile(fileext = ".txt")
  writeLines(final_text, temp_file, useBytes = TRUE)
  
  return(list(
    success = TRUE,
    output_file = temp_file,
    processed_count = length(processed_files),
    failed_count = length(failed_files),
    processed_files = processed_files,
    failed_files = failed_files,
    message = paste0("Successfully processed ", length(processed_files), " files. ", 
                     ifelse(length(failed_files) > 0, 
                            paste0(length(failed_files), " files failed."), ""))
  ))
}

ui <- page_sidebar(
  title = "Document to Text Converter",
  
  sidebar = sidebar(
    width = 350,
    
    card(
      card_header("Select Input Folder"),
      textInput(
        "input_folder",
        "Folder Path:",
        value = "/media/usb/documents",  # Default USB mount path
        placeholder = "/path/to/your/documents"
      ),
      helpText("Enter the full path to the folder containing your documents."),
      helpText("Example: /media/usb/my_documents or /home/user/Documents")
    ),
    
    card(
      card_header("Processing Options"),
      textInput(
        "output_filename",
        "Output Filename:",
        value = "",
        placeholder = "combined_documents.txt"
      ),
      helpText("Leave empty for auto-generated filename with timestamp."),
      
      br(),
      actionButton(
        "process_docs",
        "Process Documents",
        class = "btn-primary",
        width = "100%"
      )
    )
  ),
  
  # Main panel
  card(
    card_header("Processing Results"),
    
    conditionalPanel(
      condition = "output.show_results",
      
      fluidRow(
        col_widths = c(6, 6),
        
        value_box(
          title = "Files Processed",
          value = textOutput("processed_count"),
          showcase = icon("file-text"),
          theme = "primary"
        ),
        
        value_box(
          title = "Files Failed",
          value = textOutput("failed_count"),
          showcase = icon("exclamation-triangle"),
          theme = "warning"
        )
      ),
      
      br(),
      
      fluidRow(
        col_widths = 12,
        card(
          card_header("Download Combined Text File"),
          downloadButton(
            "download_text",
            "Download Combined Text File",
            class = "btn-success",
            style = "margin: 10px;"
          ),
          br(),
          textOutput("download_info")
        )
      ),
      
      br(),
      
      card(
        card_header("File Processing Details"),
        tabsetPanel(
          tabPanel(
            "Processed Files",
            br(),
            DT::dataTableOutput("processed_files_table")
          ),
          tabPanel(
            "Failed Files",
            br(),
            DT::dataTableOutput("failed_files_table")
          )
        )
      )
    ),
    
    conditionalPanel(
      condition = "!output.show_results",
      div(
        class = "text-center",
        style = "margin-top: 50px;",
        h4("Ready to Process Documents"),
        p("Select an input folder and click 'Process Documents' to begin."),
        p("Supported formats: .docx, .doc, .gdoc")
      )
    )
  )
)

server <- function(input, output, session) {
  
  # Reactive values to store results
  processing_results <- reactiveValues(
    success = FALSE,
    data = NULL
  )
  
  # Process documents when button is clicked
  observeEvent(input$process_docs, {
    
    # Validate input folder
    if (is.null(input$input_folder) || input$input_folder == "") {
      showNotification("Please enter a folder path.", type = "error")
      return()
    }
    
    if (!dir.exists(input$input_folder)) {
      showNotification("The specified folder does not exist.", type = "error")
      return()
    }
    
    # Show processing notification
    showNotification("Processing documents... This may take a while.", type = "message", duration = NULL, id = "processing")
    
    # Process documents
    output_filename <- if (input$output_filename != "") input$output_filename else NULL
    
    result <- convert_docs_to_text(input$input_folder, output_filename)
    
    # Remove processing notification
    removeNotification("processing")
    
    if (result$success) {
      processing_results$success <- TRUE
      processing_results$data <- result
      showNotification(result$message, type = "success")
    } else {
      showNotification(result$message, type = "error")
    }
  })
  
  # Show/hide results panel
  output$show_results <- reactive({
    processing_results$success
  })
  outputOptions(output, "show_results", suspendWhenHidden = FALSE)
  
  # Display processed count
  output$processed_count <- renderText({
    if (processing_results$success) {
      as.character(processing_results$data$processed_count)
    } else {
      "0"
    }
  })
  
  # Display failed count
  output$failed_count <- renderText({
    if (processing_results$success) {
      as.character(processing_results$data$failed_count)
    } else {
      "0"
    }
  })
  
  # Download handler for combined text file
  output$download_text <- downloadHandler(
    filename = function() {
      if (input$output_filename != "") {
        if (!grepl("\\.txt$", input$output_filename)) {
          paste0(input$output_filename, ".txt")
        } else {
          input$output_filename
        }
      } else {
        paste0("combined_documents_", format(Sys.time(), "%Y%m%d_%H%M%S"), ".txt")
      }
    },
    content = function(file) {
      if (processing_results$success && !is.null(processing_results$data$output_file)) {
        file.copy(processing_results$data$output_file, file)
      }
    }
  )
  
  # Download info text
  output$download_info <- renderText({
    if (processing_results$success) {
      paste("Combined text file ready for download containing", 
            processing_results$data$processed_count, "documents.")
    }
  })
  
  # Table of processed files
  output$processed_files_table <- DT::renderDataTable({
    if (processing_results$success && length(processing_results$data$processed_files) > 0) {
      data.frame(
        "File Name" = basename(processing_results$data$processed_files),
        "Full Path" = processing_results$data$processed_files,
        stringsAsFactors = FALSE
      )
    } else {
      data.frame("File Name" = character(0), "Full Path" = character(0))
    }
  }, options = list(pageLength = 10, scrollX = TRUE))
  
  # Table of failed files
  output$failed_files_table <- DT::renderDataTable({
    if (processing_results$success && length(processing_results$data$failed_files) > 0) {
      data.frame(
        "File Name" = basename(processing_results$data$failed_files),
        "Full Path" = processing_results$data$failed_files,
        stringsAsFactors = FALSE
      )
    } else {
      data.frame("File Name" = character(0), "Full Path" = character(0))
    }
  }, options = list(pageLength = 10, scrollX = TRUE))
}

shinyApp(ui = ui, server = server)
