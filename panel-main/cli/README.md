# NEXGUARD CLI

A modern, type-safe command-line interface for managing NEXGUARD, built with Typer. NEXGUARD supports both [Xray-core](https://github.com/XTLS/Xray-core) and [WireGuard](https://www.wireguard.com/).

## Features

-   🎯 Type-safe CLI with rich output
-   🔒 One-time temp key generation for owner setup
-   ⌨️ Simple project-root and installed-service usage

## Installation

The CLI is included with NEXGUARD and can be used directly:

```bash
NEXGUARD cli --help

# Or from the project root
uv run nexguard-cli.py --help
```

## Usage

### General Commands

```bash
# Show version
nexguard cli version

# Generate a one-time temp key for owner setup
nexguard cli generate-temp-key

# Show help
nexguard cli --help
```

### Owner Setup

Admin management is handled from the dashboard. For owner setup, reset, delete, or upgrade operations, generate a one-time temp key and use it on the dashboard login page.

```bash
nexguard cli generate-temp-key
```
