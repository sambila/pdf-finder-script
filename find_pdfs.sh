#!/bin/bash

# PDF Finder Script
# Finds all PDF files from current directory recursively
# Works on macOS and Linux/Debian systems
# 
# Author: PDF Finder Script
# Version: 1.2.0
# License: MIT

set -euo pipefail  # Exit on error, undefined vars, pipe failures

# Constants - only these are readonly
readonly SCRIPT_NAME="$(basename "$0")"
readonly SCRIPT_VERSION="1.2.0"
readonly DEFAULT_OUTPUT_FILE="pdf_report.txt"

# Temporary directory
TEMP_DIR=$(mktemp -d)
readonly TEMP_DIR

# Global variables - NOT readonly so they can be modified
OUTPUT_FILE="$DEFAULT_OUTPUT_FILE"
QUIET=false
DEBUG=false

# Colors for output
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly BLUE='\033[0;34m'
readonly NC='\033[0m' # No Color

# Cleanup function
cleanup() {
    local exit_code=$?
    [[ -d "$TEMP_DIR" ]] && rm -rf "$TEMP_DIR"
    exit $exit_code
}

# Set trap for cleanup
trap cleanup EXIT INT TERM

# Logging functions
log_info() {
    [[ "$QUIET" == "true" ]] && return
    echo -e "${BLUE}[INFO]${NC} $1" >&2
}

# Progress bar function
show_progress() {
    [[ "$QUIET" == "true" ]] && return

    local current=$1
    local total=$2
    local percent=$((current * 100 / total))
    local width=50
    local completed_width=$((width * percent / 100))
    local remaining_width=$((width - completed_width))

    # Create the bar
    local bar=""
    for ((i=0; i<completed_width; i++)); do bar+="="; done
    for ((i=0; i<remaining_width; i++)); do bar+=" "; done

    # Print the bar
    printf "\r${BLUE}[INFO]${NC} Processing: [%s] %d/%d (%d%%)" "$bar" "$current" "$total" "$percent"

    # Print newline when done
    if [[ $current -eq $total ]]; then
        echo ""
    fi
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1" >&2
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1" >&2
}

log_success() {
    [[ "$QUIET" == "true" ]] && return
    echo -e "${GREEN}[SUCCESS]${NC} $1" >&2
}

# Help function
show_help() {
    cat << EOF
$SCRIPT_NAME v$SCRIPT_VERSION

USAGE:
    $SCRIPT_NAME [OPTIONS]

DESCRIPTION:
    Recursively finds all PDF files from the current directory and generates
    a comprehensive report with file names, sizes, MD5 checksums, and statistics.

OPTIONS:
    -o, --output FILE    Output file name (default: pdf_report.txt)
    -h, --help          Show this help message
    -v, --version       Show version information
    -q, --quiet         Suppress non-error output
    -d, --debug         Enable debug mode

EXAMPLES:
    $SCRIPT_NAME                    # Basic usage
    $SCRIPT_NAME -o my_report.txt   # Custom output file
    $SCRIPT_NAME -q                 # Quiet mode

NOTE:
    This script calculates MD5 checksums for each PDF file, which may take
    some time for large files or directories with many PDFs.

EOF
}

# Version function
show_version() {
    echo "$SCRIPT_NAME version $SCRIPT_VERSION"
}

# Size formatting function
format_size() {
    local size=$1
    
    # Validate input
    if [[ ! "$size" =~ ^[0-9]+$ ]]; then
        echo "0B"
        return 1
    fi
    
    # Try numfmt first (Linux)
    if command -v numfmt >/dev/null 2>&1; then
        numfmt --to=iec-i --suffix=B "$size" 2>/dev/null && return 0
    fi
    
    # Pure bash implementation
    local units=("B" "KB" "MB" "GB" "TB" "PB")
    local unit_index=0
    local remainder=0

    # Loop to find the correct unit and integer part
    while (( size >= 1024 && unit_index < ${#units[@]} - 1 )); do
        remainder=$((size % 1024))
        size=$((size / 1024))
        ((unit_index++))
    done

    if [[ $unit_index -gt 0 ]]; then
        local decimal=$((remainder * 10 / 1024))
        if [[ $decimal -gt 0 ]]; then
            echo "${size}.${decimal}${units[$unit_index]}"
        else
            echo "${size}${units[$unit_index]}"
        fi
    else
        echo "${size}${units[$unit_index]}"
    fi
}

# Calculate MD5 checksum
calculate_md5() {
    local file="$1"
    
    # Try different MD5 commands for cross-platform compatibility
    if command -v md5sum >/dev/null 2>&1; then
        # Linux
        md5sum "$file" 2>/dev/null | cut -d' ' -f1
    elif command -v md5 >/dev/null 2>&1; then
        # macOS
        md5 -q "$file" 2>/dev/null
    else
        # Fallback - no MD5 available
        echo "N/A"
    fi
}

# Validate output file
validate_output_file() {
    local output_file="$1"
    local output_dir
    
    output_dir=$(dirname "$output_file")
    
    # Check if directory exists and is writable
    if [[ ! -d "$output_dir" ]]; then
        log_error "Output directory '$output_dir' does not exist"
        return 1
    fi
    
    if [[ ! -w "$output_dir" ]]; then
        log_error "Output directory '$output_dir' is not writable"
        return 1
    fi
    
    # Check if file exists and is writable
    if [[ -f "$output_file" ]] && [[ ! -w "$output_file" ]]; then
        log_error "Output file '$output_file' exists but is not writable"
        return 1
    fi
    
    return 0
}

# Parse command line arguments
parse_args() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            -o|--output)
                if [[ -n "${2:-}" ]]; then
                    OUTPUT_FILE="$2"
                    shift 2
                else
                    log_error "Option $1 requires an argument"
                    return 1
                fi
                ;;
            -h|--help)
                show_help
                exit 0
                ;;
            -v|--version)
                show_version
                exit 0
                ;;
            -q|--quiet)
                QUIET=true
                shift
                ;;
            -d|--debug)
                DEBUG=true
                set -x
                shift
                ;;
            -*)
                log_error "Unknown option: $1"
                show_help
                return 1
                ;;
            *)
                log_error "Unexpected argument: $1"
                show_help
                return 1
                ;;
        esac
    done
    
    return 0
}

# Search for PDF files and process them
search_and_process_files() {
    local temp_file="$1"
    local total_found=0
    local processed_count=0

    log_info "Searching for PDF files..."

    # Find PDF files
    local find_result=0
    find . -type f -iname "*.pdf" -print0 > "$TEMP_DIR/filelist.tmp" 2>/dev/null || find_result=$?

    if [[ $find_result -ne 0 && $find_result -ne 1 ]]; then
        log_error "Failed to search for PDF files (find returned $find_result)"
        return 1
    fi

    if [[ ! -s "$TEMP_DIR/filelist.tmp" ]]; then
        log_warn "No PDF files found."
        return 0
    fi

    total_found=$(grep -c . "$TEMP_DIR/filelist.tmp" 2>/dev/null || echo "0")
    log_info "Found $total_found PDF files. Processing with MD5 checksums..."

    # Process files
    while IFS= read -r -d '' file; do
        [[ ! -f "$file" ]] && continue
        ((processed_count++))

        show_progress "$processed_count" "$total_found"

        if [[ -r "$file" ]]; then
            local size
            size=$(stat -c%s "$file" 2>/dev/null || stat -f%z "$file" 2>/dev/null || echo "0")
            
            local clean_path="${file#./}"
            local formatted_size
            formatted_size=$(format_size "$size")
            local md5_hash
            md5_hash=$(calculate_md5 "$file")
            
            printf '%s|%s|%s|%s\n' "$clean_path" "$size" "$formatted_size" "$md5_hash" >> "$temp_file"
        else
            log_warn "Cannot read file: $file"
        fi
    done < "$TEMP_DIR/filelist.tmp"

    return 0
}

# Generate the final report
generate_report() {
    local temp_file="$1"
    local total_files
    local total_size
    local duplicates_file="$TEMP_DIR/duplicates.tmp"

    # Header for the file list
    echo "PDF File Details" >> "$OUTPUT_FILE"
    echo "----------------" >> "$OUTPUT_FILE"

    # Sort by size and create main report body
    sort -t'|' -k2,2nr "$temp_file" | while IFS='|' read -r filepath size formatted_size md5_hash; do
        {
            echo "  File: $filepath"
            echo "  Size: $formatted_size"
            echo "  MD5:  $md5_hash"
            echo ""
        } >> "$OUTPUT_FILE"
    done

    total_files=$(wc -l < "$temp_file")
    total_size=$(awk -F'|' '{sum += $2} END {print sum+0}' "$temp_file")

    # Find duplicates
    awk -F'|' 'NF==4 && $4 != "N/A" {count[$4]++; files[$4]=files[$4] $1 "\n"} END {for (md5 in count) if (count[md5]>1) print md5 "\n" files[md5]}' "$temp_file" > "$duplicates_file"

    # Add summary
    {
        echo "Summary"
        echo "-------"
        echo "  Total PDF files: $total_files"
        echo "  Total size:      $(format_size "$total_size")"

        if (( total_files > 0 )); then
            echo "  Average size:    $(format_size "$((total_size / total_files))")"
        fi
        echo ""
    } >> "$OUTPUT_FILE"

    # Add duplicate information if any found
    if [[ -s "$duplicates_file" ]]; then
        {
            echo "Duplicate Files Detected"
            echo "------------------------"
            while read -r md5 && read -r -d '' file_list; do
                echo "  MD5: $md5"
                echo -n "$file_list" | sed 's/^/    - /'
                echo ""
            done < "$duplicates_file"
        } >> "$OUTPUT_FILE"
    fi

    {
        echo ""
        echo "Search completed: $(date -Iseconds 2>/dev/null || date)"
    } >> "$OUTPUT_FILE"

    # Log summary info to console
    log_success "Report generated successfully!"
    log_info "Found $total_files PDF files ($(format_size "$total_size"))"

    if [[ -s "$duplicates_file" ]]; then
        log_warn "Found duplicate files with the same MD5 checksum. See report for details."
    fi
}

# Main function
main() {
    local start_time
    start_time=$(date +%s)

    if ! validate_output_file "$OUTPUT_FILE"; then
        return 1
    fi

    log_info "Starting PDF search from: $(pwd)"
    log_info "Output file: $OUTPUT_FILE"

    # Create report header
    cat > "$OUTPUT_FILE" << EOF
PDF FILES REPORT
================
Generated: $(date -Iseconds 2>/dev/null || date)
Start directory: $(pwd)
System: $(uname -s) $(uname -r 2>/dev/null || echo "")
Script version: $SCRIPT_VERSION

EOF

    local temp_file="$TEMP_DIR/pdf_list.tmp"
    if ! search_and_process_files "$temp_file"; then
        return 1
    fi

    if [[ ! -s "$temp_file" ]]; then
        cat >> "$OUTPUT_FILE" << EOF

No PDF files found.

SUMMARY
=======
Total PDF files: 0
Total size: 0B
Search completed: $(date -Iseconds 2>/dev/null || date)
Processing time: $(($(date +%s) - start_time)) seconds
EOF
        log_info "Search completed - no PDFs found"
        return 0
    fi

    generate_report "$temp_file"

    # Append processing time to the report
    echo "Processing time: $(($(date +%s) - start_time)) seconds" >> "$OUTPUT_FILE"

    # Show preview unless in quiet mode
    if [[ "$QUIET" == "false" ]]; then
        echo ""
        echo "Preview of report:"
        echo "=================="
        head -n 25 "$OUTPUT_FILE"
        
        if (( $(wc -l < "$OUTPUT_FILE") > 25 )); then
            echo "..."
            echo "(truncated - see $OUTPUT_FILE for full report)"
        fi
    fi

    return 0
}


# Script entry point
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    # Parse arguments
    if ! parse_args "$@"; then
        exit 1
    fi
    
    # Run main function
    if ! main; then
        log_error "Script failed to complete successfully"
        exit 1
    fi
fi