<!-- GODOT_MCP_SKILL_BEGIN -->
# Godot MCP for RoofTopRooftop

The Funplay MCP addon (`funplay_mcp`) is **disabled** — its `http://127.0.0.1:8765/` endpoint and
`res://.funplay/skills/funplay-godot-project.md` skill no longer apply. Two integrations replaced it:

## godot-mcp-toolkit (primary — configured in `.mcp.json`)
- Launched via `npx -y @npgamedev/godot-mcp-server@latest`.
- Pairs with the `MCPRuntimeServer` autoload (`addons/godot_mcp_toolkit/runtime/mcp_runtime_server.gd`)
  for runtime tools: screenshots, input simulation, debugger logs, `execute_code`.
- Requires the Godot editor running with this project open.

## Godot MCP Native (`addons/godot_mcp/`, vendored)
- Editor plugin "Godot MCP Native" — runs entirely inside Godot, no Node.js dependency (~155 tools).
- HTTP transport on port **9080** by default; `auto_start` is false, so start it from the editor's
  MCP dock/toolbar before connecting.
- Ships the `MCPRuntimeProbe` autoload (`addons/godot_mcp/runtime/mcp_runtime_probe.gd`).

Start the Godot editor with the relevant plugin enabled before using these tools.
<!-- GODOT_MCP_SKILL_END -->