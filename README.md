# DevContainer Features

Collection of DevContainer features for Google Cloud and AI tools.

## Available Features

| Feature | Description | Documentation |
|---------|-------------|---------------|
| [gcloud-cli](./src/gcloud-cli) | Google Cloud CLI (gcloud) and related tools | [README](./src/gcloud-cli/README.md) |
| [gemini-cli](./src/gemini-cli) | Google Gemini CLI with Node.js and nvm | [README](./src/gemini-cli/README.md) |
| [codex](./src/codex) | OpenAI Codex with Node.js and nvm | [README](./src/codex/README.md) |
| [t3-code](./src/t3-code) | Open the dev container from the T3 Code desktop app over SSH, without publishing a port | [README](./src/t3-code/README.md) |

## Usage

Add features to your `.devcontainer/devcontainer.json`:

```json
{
  "features": {
    "ghcr.io/sammrai/devcontainer-features/gcloud-cli:1": {},
    "ghcr.io/sammrai/devcontainer-features/gemini-cli:1": {},
    "ghcr.io/sammrai/devcontainer-features/codex:1": {},
    "ghcr.io/sammrai/devcontainer-features/t3-code:1": {}
  }
}
```

## Platform Support

All features support Debian/Ubuntu-based containers.
