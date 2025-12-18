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
├── Generate Alt Text.workflow/    # Automator Quick Action (contains inline script)
│   └── Contents/
│       ├── document.wflow         # Workflow definition with embedded shell script
│       └── Info.plist             # Service configuration
├── generate_alttext.sh            # Standalone shell script (for testing/development)
├── test/                          # Test images directory
└── CLAUDE.md                      # This file
```

**Note:** The workflow contains an embedded copy of the script. Changes to `generate_alttext.sh` must also be applied to the inline script in `document.wflow`.

## Setup

### 1. Store OpenRouter API Key in 1Password

1. Sign up at https://openrouter.ai/
2. Generate an API key
3. Install [1Password CLI](https://1password.com/downloads/command-line/)
4. Enable CLI integration in 1Password app:
   - Settings → Developer → Integrate with 1Password CLI
5. Create the API key item in 1Password:
   - Vault: **Private**
   - Title: **OpenRouter API Key**
   - Field: **password** (contains the API key value)

Alternatively, create via CLI:

```bash
op item create --category=login --title="OpenRouter API Key" --vault=Private password=your_api_key_here
```

### 2. Install the Service

1. Double-click `Generate Alt Text.workflow` to install
2. Or copy to `~/Library/Services/`

### 3. Configure Finder

The service appears under **Services** in Finder's right-click menu for image files.

## Implementation Details

### Shell Script (`generate_alttext.sh`)

The script performs these steps:

1. Validates `jq` and `op` (1Password CLI) dependencies are installed
2. Retrieves API key from 1Password using `op read`
3. For each image file argument:
   - Validates file exists and has supported extension
   - Converts HEIC to JPEG using `sips` (temp file cleaned up after)
   - Base64 encodes the image
   - Sends to OpenRouter API with vision model
   - Parses JSON response with `jq`
   - Writes alt text to `{filename}_alttext.txt`
4. Shows macOS notification on completion

### Script Functions

| Function | Purpose |
|----------|---------|
| `get_api_key()` | Retrieve API key from 1Password |
| `get_mime_type()` | Map file extension to MIME type |
| `convert_heic()` | Convert HEIC to JPEG via `sips` |
| `call_api()` | Base64 encode, build JSON payload via `jq --rawfile`, pipe to `curl` |
| `parse_response()` | Extract alt text from API response |
| `process_image()` | Main processing logic for each file |
| `show_notification()` | Display macOS notification |
| `cleanup()` | Remove temporary files (HEIC conversions) on exit |

### 1Password Access

The script retrieves the API key at runtime using the secret reference:

```bash
api_key=$(op read "op://Private/OpenRouter API Key/password" 2>/dev/null)
```

When invoked, 1Password prompts for Touch ID (or password). Sessions last 10 minutes and auto-refresh on use.

### OpenRouter API Call

- **Endpoint:** `https://openrouter.ai/api/v1/chat/completions`
- **Model:** `anthropic/claude-sonnet-4.5` (or other vision-capable model)
- **Content:** Image as base64 data URL
- **Payload handling:** Uses `jq --rawfile` to read base64 data and pipes to `curl -d @-` to avoid shell argument length limits with large images

### Alt Text Prompt

```
You write alt text for any image pasted in by the user. Alt text is always presented on a single line so it can be used easily in Markdown images. All text on the image (for screenshots etc) must be exactly included. A short note describing the nature of the image itself should go first. Any quotation marks or other punctuation needs to be cancelled out.
```

## Dependencies

- macOS with Automator
- `op` (1Password CLI) - install from [1password.com](https://1password.com/downloads/command-line/)
- `curl` (built into macOS)
- `jq` (for JSON parsing) - install via `brew install jq`
- `base64` (built into macOS)
- `sips` (for HEIC conversion, built into macOS)
- `osascript` (for notifications, built into macOS)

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

# Test multiple images
./generate_alttext.sh image1.jpg image2.png photo.HEIC

# Verify API key is accessible via 1Password
op read "op://Private/OpenRouter API Key/password"

# Install jq if needed
brew install jq

# Reinstall workflow after changes
cp -R "Generate Alt Text.workflow" ~/Library/Services/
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
