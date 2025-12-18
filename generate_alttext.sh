#!/bin/bash
# generate_alttext.sh - Generate alt text for images using OpenRouter API
# Part of folderaction-alttext macOS Quick Action

set -euo pipefail

#######################################
# Configuration
#######################################
readonly OP_SECRET_REF="op://Private/OpenRouter API Key/password"
readonly API_ENDPOINT="https://openrouter.ai/api/v1/chat/completions"
readonly MODEL="anthropic/claude-sonnet-4.5"
readonly SUPPORTED_EXTENSIONS="jpg|jpeg|png|heic|webp|gif"
readonly ALT_TEXT_PROMPT="You write alt text for any image pasted in by the user. Alt text is always presented on a single line so it can be used easily in Markdown images. All text on the image (for screenshots etc) must be exactly included. A short note describing the nature of the image itself should go first. Any quotation marks or other punctuation needs to be cancelled out."

# Temp files to clean up
declare -a TEMP_FILES=()

#######################################
# Utility Functions
#######################################

log_message() {
    local level="$1"
    local message="$2"
    local timestamp
    timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    echo "[$timestamp] [$level] $message" >&2
}

show_notification() {
    local title="$1"
    local message="$2"
    osascript -e "display notification \"$message\" with title \"Alt Text Generator\" subtitle \"$title\""
}

cleanup() {
    if [[ ${#TEMP_FILES[@]} -gt 0 ]]; then
        for temp_file in "${TEMP_FILES[@]}"; do
            [[ -f "$temp_file" ]] && rm -f "$temp_file"
        done
    fi
}

#######################################
# Core Functions
#######################################

get_api_key() {
    local api_key
    api_key=$(op read "$OP_SECRET_REF" 2>/dev/null) || true
    if [[ -z "$api_key" ]]; then
        show_notification "Error" "API key not found in 1Password"
        log_message "ERROR" "API key not found. Create item in 1Password: Vault=Private, Title=OpenRouter API Key, Field=password"
        exit 1
    fi
    echo "$api_key"
}

get_mime_type() {
    local extension
    extension=$(echo "$1" | tr '[:upper:]' '[:lower:]')
    case "$extension" in
        jpg|jpeg) echo "image/jpeg" ;;
        png)      echo "image/png" ;;
        gif)      echo "image/gif" ;;
        webp)     echo "image/webp" ;;
        heic)     echo "image/jpeg" ;;  # After conversion
        *)        echo "" ;;
    esac
}

convert_heic() {
    local input_file="$1"
    local temp_file="${TMPDIR:-/tmp}/alttext_$$_$(basename "${input_file%.*}").jpg"

    if ! sips -s format jpeg "$input_file" --out "$temp_file" >/dev/null 2>&1; then
        log_message "ERROR" "HEIC conversion failed: $input_file"
        return 1
    fi

    TEMP_FILES+=("$temp_file")
    echo "$temp_file"
}

encode_image() {
    local file_path="$1"
    base64 -i "$file_path" | tr -d '\n'
}

call_api() {
    local image_file="$1"
    local mime_type="$2"
    local api_key="$3"

    # Build JSON payload using jq with --rawfile to avoid argument length limits
    # Then pipe to curl via stdin to avoid "Argument list too long" error
    jq -n \
        --arg model "$MODEL" \
        --arg prompt "$ALT_TEXT_PROMPT" \
        --arg mime "$mime_type" \
        --rawfile image <(base64 -i "$image_file" | tr -d '\n') \
        '{
            model: $model,
            messages: [{
                role: "user",
                content: [
                    {type: "text", text: $prompt},
                    {type: "image_url", image_url: {url: ("data:" + $mime + ";base64," + $image)}}
                ]
            }],
            max_tokens: 1024
        }' | curl -s -X POST "$API_ENDPOINT" \
        -H "Authorization: Bearer $api_key" \
        -H "Content-Type: application/json" \
        -H "HTTP-Referer: https://github.com/user/folderaction-alttext" \
        -H "X-Title: Alt Text Generator" \
        -d @-
}

parse_response() {
    local response="$1"
    local alt_text

    # Check for API error
    if echo "$response" | jq -e '.error' >/dev/null 2>&1; then
        local error_msg
        error_msg=$(echo "$response" | jq -r '.error.message // .error')
        echo "Error: $error_msg"
        return 1
    fi

    # Extract content
    alt_text=$(echo "$response" | jq -r '.choices[0].message.content // empty')
    if [[ -z "$alt_text" ]]; then
        echo "Error: Empty response from API"
        return 1
    fi

    echo "$alt_text"
}

process_image() {
    local input_file="$1"
    local api_key="$2"

    # Validate file exists
    if [[ ! -f "$input_file" ]]; then
        log_message "ERROR" "File not found: $input_file"
        return 1
    fi

    # Get file info
    local dir_path
    local filename
    local extension
    dir_path=$(dirname "$input_file")
    filename=$(basename "$input_file")
    extension="${filename##*.}"
    extension=$(echo "$extension" | tr '[:upper:]' '[:lower:]')

    # Validate extension
    if ! [[ "$extension" =~ ^($SUPPORTED_EXTENSIONS)$ ]]; then
        log_message "SKIP" "Unsupported format: $extension"
        return 0
    fi

    # Handle HEIC conversion
    local process_file="$input_file"
    if [[ "$extension" == "heic" ]]; then
        process_file=$(convert_heic "$input_file")
        if [[ -z "$process_file" ]]; then
            return 1
        fi
    fi

    # Get MIME type
    local mime_type
    mime_type=$(get_mime_type "$extension")

    # Call API (pass file path, not base64 - encoding happens inside call_api)
    log_message "INFO" "Processing: $filename"

    local response
    response=$(call_api "$process_file" "$mime_type" "$api_key")

    # Parse response
    local alt_text
    if ! alt_text=$(parse_response "$response"); then
        # Write error to output file
        local base_name="${filename%.*}"
        local output_file="${dir_path}/${base_name}_alttext.txt"
        echo "$alt_text" > "$output_file"
        log_message "ERROR" "API error for $filename - see $output_file"
        return 1
    fi

    # Generate output filename
    local base_name="${filename%.*}"
    local output_file="${dir_path}/${base_name}_alttext.txt"

    # Write output
    echo "$alt_text" > "$output_file"
    log_message "SUCCESS" "Created: $output_file"
}

#######################################
# Main Execution
#######################################

main() {
    # Validate dependencies
    if ! command -v jq &>/dev/null; then
        show_notification "Error" "jq is required. Install with: brew install jq"
        log_message "ERROR" "jq not found. Install with: brew install jq"
        exit 1
    fi

    if ! command -v op &>/dev/null; then
        show_notification "Error" "1Password CLI required. Install from: https://1password.com/downloads/command-line/"
        log_message "ERROR" "1Password CLI (op) not found"
        exit 1
    fi

    # Check for arguments
    if [[ $# -eq 0 ]]; then
        echo "Usage: $0 <image_file> [image_file...]"
        echo "Generates alt text for images using OpenRouter API"
        exit 1
    fi

    # Get API key once
    local api_key
    api_key=$(get_api_key)

    # Set trap for cleanup
    trap cleanup EXIT

    # Process each file
    local success_count=0
    local error_count=0

    for file in "$@"; do
        if process_image "$file" "$api_key"; then
            ((success_count++)) || true
        else
            ((error_count++)) || true
        fi
    done

    # Final notification
    if [[ $error_count -eq 0 ]]; then
        show_notification "Complete" "Generated alt text for $success_count image(s)"
    else
        show_notification "Partial Complete" "$success_count succeeded, $error_count failed"
    fi
}

main "$@"
