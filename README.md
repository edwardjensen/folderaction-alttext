# Alt Text Generator

A macOS Quick Action that generates accessibility alt text for images using AI.

Right-click any image in Finder → **Quick Actions** → **Generate Alt Text**

The alt text is saved as `{filename}_alttext.txt` alongside the original image.

## Features

- Works with JPEG, PNG, HEIC, WebP, and GIF images
- Automatically converts HEIC to JPEG for API compatibility
- Uses Claude's vision capabilities via OpenRouter
- Outputs single-line alt text suitable for Markdown
- macOS notifications for completion status

## Requirements

- macOS with Automator
- [1Password CLI](https://1password.com/downloads/command-line/) for secure API key storage
- [jq](https://jqlang.github.io/jq/) for JSON parsing (`brew install jq`)
- [OpenRouter](https://openrouter.ai/) API key

## Installation

### 1. Install Dependencies

```bash
# Install jq
brew install jq

# Install 1Password CLI (if not already installed)
# Download from: https://1password.com/downloads/command-line/
```

### 2. Store Your API Key

1. Get an API key from [OpenRouter](https://openrouter.ai/)
2. Enable CLI integration in 1Password: **Settings → Developer → Integrate with 1Password CLI**
3. Create an item in 1Password:
   - **Vault:** Private
   - **Title:** OpenRouter API Key
   - **Field:** password (containing your API key)

Or via CLI:
```bash
op item create --category=login --title="OpenRouter API Key" --vault=Private password=your_api_key_here
```

### 3. Install the Service

Double-click `Generate Alt Text.workflow` to install, or copy manually:

```bash
cp -R "Generate Alt Text.workflow" ~/Library/Services/
```

## Usage

1. Select one or more image files in Finder
2. Right-click → **Quick Actions** → **Generate Alt Text**
3. Authenticate with 1Password (Touch ID or password)
4. Alt text files appear alongside the images

## Example

| Input | Output |
|-------|--------|
| `photo.jpg` | `photo_alttext.txt` |
| `IMG_1234.HEIC` | `IMG_1234_alttext.txt` |

## Development

Test the script directly:

```bash
./generate_alttext.sh /path/to/image.jpg
```

Verify 1Password access:

```bash
op read "op://Private/OpenRouter API Key/password"
```

## Configuration

The default model is `anthropic/claude-sonnet-4.5`. To change it, edit the `MODEL` variable in:
- `generate_alttext.sh` (for CLI usage)
- `Generate Alt Text.workflow/Contents/document.wflow` (for Finder integration)

## License

MIT
