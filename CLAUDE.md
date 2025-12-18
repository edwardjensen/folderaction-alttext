# Alt Text Generator macOS Service

A macOS Quick Action/Service that generates accessibility alt text for images using AI via OpenRouter.

> **Note to Claude:** This file must be kept in sync with the codebase. When modifying any code in this project, update the relevant sections of this document to reflect those changes.

## Overview

This service allows you to right-click on any image file in Finder and generate descriptive alt text. The alt text is saved as a companion `.txt` file alongside the original image.

**Example:** `IMG_1234.jpg` → `IMG_1234_alttext.txt`

## Architecture

- **Type:** macOS Automator Quick Action (Service)
- **Trigger:** Right-click context menu on image files
- **AI Provider:** OpenRouter API (supports multiple vision models)
- **Output:** Text file with alt text in the same directory as the source image

## Components

```
folderaction-alttext/
├── Generate Alt Text.workflow/    # Automator Quick Action
├── generate_alttext.sh            # Shell script called by Automator
└── CLAUDE.md                      # This file
```

## Setup

### 1. Store OpenRouter API Key in Keychain

1. Sign up at https://openrouter.ai/
2. Generate an API key
3. Store the key in macOS Keychain:

```bash
security add-generic-password -a "$USER" -s "openrouter-api-key" -w "your_api_key_here"
```

To update an existing key:

```bash
security delete-generic-password -a "$USER" -s "openrouter-api-key" 2>/dev/null
security add-generic-password -a "$USER" -s "openrouter-api-key" -w "your_new_api_key_here"
```

### 2. Install the Service

1. Double-click `Generate Alt Text.workflow` to install
2. Or copy to `~/Library/Services/`

### 3. Configure Finder

The service appears under **Services** in Finder's right-click menu for image files.

## Implementation Details

### Shell Script (`generate_alttext.sh`)

The script should:

1. Retrieve API key from Keychain using `security find-generic-password`
2. Accept image file path(s) as arguments
3. Base64 encode the image
4. Send to OpenRouter API with vision model
5. Parse response and write to `{filename}_alttext.txt`

### Keychain Access

Retrieve the API key in the script:

```bash
OPENROUTER_API_KEY=$(security find-generic-password -a "$USER" -s "openrouter-api-key" -w 2>/dev/null)
if [ -z "$OPENROUTER_API_KEY" ]; then
    echo "Error: API key not found in Keychain"
    exit 1
fi
```

### OpenRouter API Call

- **Endpoint:** `https://openrouter.ai/api/v1/chat/completions`
- **Model:** `anthropic/claude-3.5-sonnet` (or other vision-capable model)
- **Content:** Image as base64 data URL

### Alt Text Prompt

```
You write alt text for any image pasted in by the user. Alt text is always presented on a single line so it can be used easily in Markdown images. All text on the image (for screenshots etc) must be exactly included. A short note describing the nature of the image itself should go first. Any quotation marks or other punctuation needs to be cancelled out.
```

## Dependencies

- macOS with Automator
- `curl` (built into macOS)
- `jq` (for JSON parsing) - install via `brew install jq`
- `base64` (built into macOS)

## File Naming Convention

| Input | Output |
|-------|--------|
| `photo.jpg` | `photo_alttext.txt` |
| `IMG_1234.HEIC` | `IMG_1234_alttext.txt` |
| `screenshot.png` | `screenshot_alttext.txt` |

## Supported Image Formats

- JPEG (.jpg, .jpeg)
- PNG (.png)
- HEIC (.heic)
- WebP (.webp)
- GIF (.gif)

## Error Handling

- API errors are written to the output text file
- Missing API key shows notification
- Unsupported formats are skipped

## Development Commands

```bash
# Test script directly
./generate_alttext.sh /path/to/image.jpg

# Verify API key is stored in Keychain
security find-generic-password -a "$USER" -s "openrouter-api-key" -w

# Install jq if needed
brew install jq
```

---

## Maintenance Guidelines

**Keep this document up to date.** When making changes to:

- `generate_alttext.sh` → Update the "Implementation Details" and "Shell Script" sections
- Supported file formats → Update "Supported Image Formats"
- API configuration → Update "OpenRouter API Call" section
- Dependencies → Update "Dependencies" section
- New files added → Update "Components" tree
- Error handling logic → Update "Error Handling" section
- The prompt → Update "Alt Text Prompt" section
