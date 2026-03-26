# OpenClaw Windows Official Source Verification

Date: 2026-03-26
Folder: `D:\OpenClaw`

## What I verified

- Official repo: `https://github.com/openclaw/openclaw`
- Latest stable release tag: `v2026.3.24`
- Git tag verification: `verified = true`
- Official Windows docs say:
  - Windows is supported
  - WSL2 is the recommended path
  - Native Windows works for core CLI/Gateway flows, with caveats

## Recommended file in this folder

Use this file if you want the official Windows installer script pinned to the official GitHub project:

- `openclaw-install.ps1`
- Local SHA256: `4A2907E2EA521DC1E81EBD6E57EE9AB2269D633101A5FE398C3B55DFC0D99040`

This file was downloaded from the official GitHub repository path for `openclaw/openclaw` and matches the installer content published in the latest stable release tag.

For the recommended WSL2 path, this folder also keeps the pinned Linux installer from the same verified tag:

- `openclaw-install-linux.sh`
- Local SHA256: `4D60ECBF982EDE00DEBC025EF0D4D3252210C07FBD620FBCBE6697FA80F5A903`

This file was downloaded from the official GitHub repository path for `openclaw/openclaw` and is intended for use inside `Ubuntu-24.04` under WSL2.

## Comparison sample

I also downloaded the current website-served script only for comparison:

- `openclaw-install-site-unverified.ps1`
- Local SHA256: `AEE1CB42DD60D41E2E3E2A235DFEC1DB98CA9536314833FFBF61FBCD1E799490`

Important:

- This website-served script did not hash-match the installer content from the latest verified GitHub release tag.
- That mismatch does not prove compromise by itself. It may be version skew or website distribution drift.
- Because the reason is not established here, the safer choice is to use `openclaw-install.ps1`.

## Local helper file

This folder also keeps one local helper script:

- `wsl-openclaw-postinstall.sh`

This file is not an upstream OpenClaw installer. It is a local convenience helper used to append `~/.npm-global/bin` to the WSL shell startup files and then verify `openclaw --version`.

## Official references

- Repo: `https://github.com/openclaw/openclaw`
- Release: `https://github.com/openclaw/openclaw/releases/tag/v2026.3.24`
- Windows docs: `https://github.com/openclaw/openclaw/blob/main/docs/platforms/windows.md`
- Chinese install docs: `https://github.com/openclaw/openclaw/blob/main/docs/zh-CN/install/index.md`
