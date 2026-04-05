# Open_Slides + OpenClaw Quickstart

This guide is the companion setup for running `OpenClaw` against the `Open_Slides` repository.

Use this when a teammate clones both repositories and wants the agent to follow the tracked PPTX workflow instead of improvising a one-off slide script.

## Assumed Local Layout

This quickstart assumes the repositories live at:

- `D:\OpenClaw`
- `D:\Open_Slides`

Those paths are intentional. The local bundle entry in `Open_Slides` points at `D:\Open_Slides\scripts\start-pptx-host.ps1`.
The bundle command uses a WSL-visible absolute path to Windows PowerShell so the gateway can spawn it from Linux without relying on `powershell.exe` being on the WSL service `PATH`.

## 1. Set Up `pptx.mcp`

Open PowerShell:

```powershell
cd D:\Open_Slides\pptx.mcp
python -m venv .venv
.venv\Scripts\activate
pip install -e .
npm install
```

## 2. Start the Windows Host Bridge

In a separate PowerShell window:

```powershell
powershell -ExecutionPolicy Bypass -File D:\Open_Slides\scripts\start-pptx-host.ps1
```

Leave that window running. It hosts the Windows-side `pptx-host` bridge that talks to native Microsoft PowerPoint COM.

## 3. Copy the OpenClaw Operator Config

Inside WSL:

```bash
cp /mnt/d/OpenClaw/openclaw.open_slides.operator.example.json /home/openclaw/.openclaw/openclaw.json
```

Then edit `/home/openclaw/.openclaw/openclaw.json` and replace:

- `REPLACE_WITH_YOUR_GATEWAY_TOKEN`

The included operator config already points the agent at:

- workspace: `/mnt/d/Open_Slides`
- model: `github-copilot/gpt-4o`
- tool profile: `coding`
- bundle/plugin install path: done in step 4

## 4. Install the `Open_Slides` Bundle

Inside WSL:

```bash
openclaw plugins install /mnt/d/Open_Slides
openclaw plugins list
```

The repo root now includes:

- `.codex-plugin/plugin.json`
- `.mcp.json`

That lets `OpenClaw` discover `pptx-host` as a local bundle instead of requiring an ad hoc manual bridge command every session.

## 5. Restart the Gateway

Inside WSL:

```bash
openclaw gateway restart
```

If the daemon is not already running, use the normal onboarding/gateway start flow first.

## 6. Validate the Working Contract

Inside WSL:

```bash
openclaw sandbox explain
openclaw plugins inspect open-slides-pptx
```

Then verify the repository contract files exist:

- `/mnt/d/Open_Slides/AGENTS.md`
- `/mnt/d/Open_Slides/pptx.mcp/docs/openclaw-operator-playbook.md`

To confirm the host bridge is really injected into the agent tool surface, run:

```bash
openclaw agent --session-id open-slides-smoke --message "Before answering, report the exact available tool names that begin with pptx_host_. If none are available, say tool-missing and stop." --json --thinking minimal
```

The agent should list:

- `pptx_host_project_init`
- `pptx_host_generate_build`
- `pptx_host_finish_pipeline`
- `pptx_host_render_review`
- `pptx_host_repair_from_review`
- `pptx_host_inspect_deck`

## 7. Recommended Smoke Prompt

Use a small test first:

```text
Operate only on the PPTX workflow in this repository.

Build a 5-slide talk deck.
Use one claim_visual page and one deterministic metric or chart page.
Keep the deck under the 25-slide hard cap.
Run finish, review, and rereview.
Report:
- project id
- output paths
- page count
- review result
- rereview delta
- changed files
```

Example command:

```bash
openclaw agent --session-id open-slides-smoke --thinking minimal --timeout 300 --json --message "You are working only inside the Open_Slides PPTX workflow. Do not read Paper/summary.md. Use the pptx_host_* tools, not ad hoc scripts. Build a polished 5-slide smoke deck for a research-tooling audience on this brief: persistent session memory is the missing capability in current multi-turn slide-editing agents; users need decks that remember preferences, preserve narrative continuity, and accept critique across sessions. Target a premium keynote-like style, keep the slide count at 5, run finishing, run review, and if review reports issues run repair and rereview once. Return only: project id, output paths, page count, and review/rereview summary."
```

## Notes

- The PowerPoint finishing/export path runs on Windows through `pptx-host`, not inside Linux.
- The agent contract is in `D:\Open_Slides\AGENTS.md`. That file should be treated as the first authority inside the repo.
- The operator prompt pack lives in `D:\Open_Slides\pptx.mcp\docs\prompt-pack.md`.
- `Paper/summary.md` is intentionally not the default input.

## Easier Local Wrapper

If you do not want to paste the long `openclaw agent` command every time, use:

```powershell
powershell -ExecutionPolicy Bypass -File D:\OpenClaw\scripts\invoke-openclaw-pptx.ps1 "请帮我继续修缮0e258e2e这个ppt"
```

The wrapper does three things:

- accepts short Chinese or English requests
- resolves a bare short id like `0e258e2e` to `pptx-host-0e258e2e` when it exists
- prints a short human-readable summary instead of the full raw JSON response

For continuation runs, it also maintains project memory files under:

- `D:\Open_Slides\pptx.mcp\.pptx_mcp_state\<project_id>\source_bundle\`
- `D:\Open_Slides\pptx.mcp\.pptx_mcp_state\<project_id>\requirements.md`
- `D:\Open_Slides\pptx.mcp\.pptx_mcp_state\<project_id>\failure_ledger.md`
- `D:\Open_Slides\pptx.mcp\.pptx_mcp_state\<project_id>\review_history.json`

Put durable source material in `source_bundle\`. The wrapper will append your latest request to `requirements.md` and refresh `review_history.json` from the project revision log.

Examples:

```powershell
powershell -ExecutionPolicy Bypass -File D:\OpenClaw\scripts\invoke-openclaw-pptx.ps1 "做一个 5 页的 keynote 风格研究工具 deck"
powershell -ExecutionPolicy Bypass -File D:\OpenClaw\scripts\invoke-openclaw-pptx.ps1 "请帮我继续修缮0e258e2e这个ppt，减少文字，增强层次"
```
