# Document Converter: Google Docs & Word to Text

A R script to convert Google Docs and Word documents from nested folders into a single consolidated text file. Perfect for combining journal entries, notes, or any collection of documents.

## Features

- 📁 **Recursive folder scanning** - Finds documents in all subfolders
- 📄 **Multiple formats** - Handles both Google Docs and .docx files
- 🔗 **Google Drive integration** - Downloads Google Docs automatically
- 📋 **Clear formatting** - Each document gets a labeled header in the output
- 🛡️ **Error handling** - Continues processing even if some files fail
- ⚙️ **Configurable** - Keep your personal paths private

## Setup

### 1. Install Required Packages

```r
install.packages(c("officer", "googledrive", "here", "fs", "purrr", "readr"))
```

### 2. Configure Your Paths

1. Copy `config.R.example` to `config.R`
2. Edit `config.R` with your actual folder paths:

```r
CONFIG_FOLDER_PATH <- "/path/to/your/documents"
CONFIG_OUTPUT_FILE <- "my_combined_documents.txt"
```

**Important**: `config.R` is git-ignored to keep your personal paths private.

### 3. Google Drive Authentication (Optional)

If you want to include Google Docs, you'll need to authenticate on first run:

```r
source("document_converter.R")
authenticate_google()
```

## Usage

### Basic Usage

```r
# Load the script
source("document_converter.R")

# Convert everything (Google Docs + local .docx files)
run_full_conversion()

# Or convert only local .docx files
run_local_only()
```

### Advanced Usage

```r
# Custom paths (overrides config.R)
convert_documents_to_text(
  folder_path = "/custom/path", 
  output_file = "custom_output.txt",
  include_google_docs = FALSE
)

# Local files only with custom settings
convert_local_docx_only(
  folder_path = "/another/path",
  output_file = "local_docs.txt"
)
```

## Output Format

The script creates a text file with:

- **Header**: Timestamp and source information
- **Document sections**: Each document separated by clear headers
- **Error logging**: Notes about any files that couldn't be processed

Example output structure:
```
COMBINED JOURNAL TEXT FILE
Generated on: 2024-01-15 14:30:25
Source: [CONFIGURED_PATH]
================================================================================

==================================================
FILE: My_Journal_Entry_1
==================================================

[Document content here...]

==================================================
FILE: Important_Notes
==================================================

[Document content here...]
```

## File Structure

```
your-repo/
├── document_converter.R    # Main script
├── config.R.example       # Template for configuration
├── config.R              # Your personal config (git-ignored)
├── .gitignore            # Protects private files
└── README.md             # This file
```

## Privacy & Security

- ✅ **config.R** is git-ignored (contains your personal paths)
- ✅ **Output files** are git-ignored (may contain personal content)
- ✅ **Google auth tokens** are git-ignored
- ✅ **Temp directories** are git-ignored and auto-cleaned

## Troubleshooting

### "config.R not found"
Copy `config.R.example` to `config.R` and set your paths.

### Google Drive authentication issues
Run `authenticate_google()` separately first, then try the conversion.

### No files found
Check that your `CONFIG_FOLDER_PATH` is correct and contains .docx files.

### Permission errors
Ensure R has read access to your source folder and write access to the output location.

## Contributing

Feel free to:
- Report issues
- Suggest improvements
- Submit pull requests

Remember to never commit personal paths or output files!

## License

MIT License - feel free to use and modify as needed.
