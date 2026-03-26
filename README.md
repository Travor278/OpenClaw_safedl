# OpenClaw Windows + WSL2 Setup Kit

This repository is meant to be uploadable and reusable as-is. It keeps the exact installer and helper files needed to reproduce a verified OpenClaw setup on Windows, with WSL2 and Docker sandboxing as the recommended path.

## Files In This Repo

- `openclaw-install.ps1` — pinned official Windows installer from `openclaw/openclaw` tag `v2026.3.24`
- `openclaw-install-linux.sh` — pinned official Linux installer from the same tag; this is the recommended installer to use inside WSL2
- `openclaw-install-site-unverified.ps1` — snapshot of the current website-served Windows installer, kept only for comparison and auditing
- `wsl-openclaw-postinstall.sh` — local helper that fixes the WSL PATH and verifies `openclaw --version`
- `openclaw.hardened.example.json` — example hardened config template for a sandboxed local gateway
- `OFFICIAL_OPENCLAW_WINDOWS_VERIFICATION.md` — provenance, hashes, and trust notes
- `THIRD_PARTY_NOTICES.md` — vendored upstream file attribution and licensing notes
- `LICENSE` — repository license
- `.gitignore` — minimal ignore rules for logs, temp files, and local machine noise
- `README.md` — this setup guide

## What You Need

- Windows 10/11 with WSL2 enabled
- `Ubuntu-24.04` installed under WSL2
- Docker Desktop with:
  - WSL2 backend enabled
  - WSL integration turned on for `Ubuntu-24.04`
- An OpenClaw model/auth provider
  - the validated setup here uses GitHub Copilot
  - default model used here: `github-copilot/gpt-5-mini`

## Trust Model

- Primary trust anchor: the official GitHub repository `https://github.com/openclaw/openclaw`
- Preferred installer copies in this repo are pinned to the verified release tag `v2026.3.24`
- The website-served installer is kept here only as a comparison sample and should not be your default choice
- Verify the hashes in `OFFICIAL_OPENCLAW_WINDOWS_VERIFICATION.md` before running anything
- For licensing details on vendored upstream files, see `THIRD_PARTY_NOTICES.md`

## Recommended Quick Start

This is the recommended Windows route: keep OpenClaw inside WSL2 and use Docker Desktop for agent sandboxing.

1. Clone or download this repository to Windows, for example `D:\OpenClaw`.
2. Install Ubuntu for WSL2:

```powershell
wsl --install -d Ubuntu-24.04
```

3. Install Docker Desktop for Windows and enable:
   - `Use WSL 2 based engine`
   - `Settings -> Resources -> WSL Integration -> Ubuntu-24.04`
4. Install OpenClaw inside WSL2 using the pinned Linux installer kept in this repo:

```powershell
wsl -d Ubuntu-24.04 -- bash -lc 'bash /mnt/d/OpenClaw/openclaw-install-linux.sh'
wsl -d Ubuntu-24.04 -- bash -lc 'bash /mnt/d/OpenClaw/wsl-openclaw-postinstall.sh'
```

5. Start the official onboarding flow:

```powershell
wsl -d Ubuntu-24.04 -- bash -lc 'openclaw onboard --install-daemon'
```

6. After Docker Desktop is running, verify that sandbox prerequisites are available:

```powershell
wsl -d Ubuntu-24.04 -- bash -lc 'docker info --format "server={{.ServerVersion}}"'
wsl -d Ubuntu-24.04 -- bash -lc 'openclaw sandbox explain'
```

## Optional Native Windows Path

If you explicitly want the native Windows installer instead of the WSL2 route, use the pinned script in this repo:

```powershell
powershell -ExecutionPolicy Bypass -File .\openclaw-install.ps1
```

That path is supported for core CLI and gateway flows, but WSL2 is the better default for sandboxed use.

## Recommended Onboarding Choices

For a low-cost, low-exposure starting point:

- Provider: `Copilot`
- Default model: `github-copilot/gpt-5-mini`
- Channels: `Skip for now`
- Search provider: `Skip for now`
- Skills: `Yes`
- Skill dependencies: `Skip for now`
- Hooks: `Skip for now`
- Hatch bot: `Do this later`

## Validated Environment

This repository was validated against the following working environment:

- OpenClaw version: `2026.3.24`
- OpenClaw install location: WSL2 (`Ubuntu-24.04`)
- Gateway mode: local, loopback-only
- Gateway port: `18789`
- Docker Desktop version: `4.65.0`
- Docker server version inside WSL: `29.2.1`
- Default model used here: `github-copilot/gpt-5-mini`

## Hardened Security Profile Used Here

The tested setup was locked down beyond the default QuickStart:

- Docker sandbox mode: `all`
- Sandbox scope: `agent`
- Workspace access: `none`
- Tool profile: `minimal`
- Explicit tool denies:
  - `group:runtime`
  - `group:fs`
  - `group:web`
  - `group:ui`
  - `group:automation`
  - `group:messaging`
  - `group:nodes`
- Elevated execution: disabled
- mDNS discovery: disabled

This turns OpenClaw into a much narrower CLI-style agent with Docker-backed isolation instead of broad host-side capability by default.

If you want a starting point for your own config, copy values from:

- `openclaw.hardened.example.json`

Do not copy the example token value literally. Replace it with your own gateway token.

## Important Cautions

- Prefer the pinned GitHub installers in this repo over the website-served installer.
- Keep the gateway bound to loopback unless you intentionally need remote access.
- Do not enable channels, broad web tools, or wide MCP/server access unless you actually need them.
- Be careful with MCP servers: even if OpenClaw itself is sandboxed, an MCP server can still expose powerful filesystem or shell operations if you configure one carelessly.
- If Docker-backed sandboxing fails in WSL with errors involving `docker-credential-desktop.exe` or Docker socket permissions, inspect `~/.docker/config.json` and the running gateway process groups. In the validated setup here, the fix was:
  - replace the broken WSL Docker credential-helper config with `{}`
  - restart WSL so `openclaw-gateway.service` picks up the `docker` supplementary group

## Recommended PPTX Path In This Environment

If you plan to use this setup for editable PowerPoint work, the best local combination found here is:

- Skill: `slides`
- MCP: `omni_mcp` using `pptx_create`, `pptx_read`, and `pptx_edit`

Recommended split:

- Use `slides` when editability, repeatability, and layout validation matter most.
- Use `omni_mcp` when you want quick tool-driven deck generation and follow-up edits.

As of `2026-03-26`, I did not find a clearly dominant big-company-maintained PPTX authoring MCP. The highest-signal public options I found were all community-maintained:

- `GongRzhe/Office-PowerPoint-MCP-Server` — most starred direct PowerPoint MCP I found, but it is currently archived
- `supercurses/powerpoint` — active and simpler, with a smaller tool surface
- `samos123/pptx-mcp` — active, lightweight, and includes slide rendering support

If you want the most feature-rich public direct MCP, look at `GongRzhe/Office-PowerPoint-MCP-Server` first but treat the archived status as a real risk.
If you want the most sensible active baseline to compare your own MCP against, `supercurses/powerpoint` is the cleaner benchmark.

## Verification

Detailed source provenance and hashes are stored in:

- `OFFICIAL_OPENCLAW_WINDOWS_VERIFICATION.md`

## License

This repository is MIT-licensed. Some installer files are vendored from upstream OpenClaw and keep their upstream provenance; see:

- `LICENSE`
- `THIRD_PARTY_NOTICES.md`

## Suggested Next Steps

- Add only the MCP servers you actually need
- Prefer PPTX-specific workflows over generic shell or filesystem MCP servers
- Run a harmless smoke test after every major sandbox or permissions change
- Re-verify provenance before upgrading OpenClaw or replacing the pinned installers in this repo
