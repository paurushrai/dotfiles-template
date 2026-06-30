#!/usr/bin/env bash
# Reproducible install of a Claude Code AI stack: plugins + MCP servers, all
# user-scoped (global, so every project gets them).
#
# This SCRIPT — not the resulting config files — is what gets versioned. The
# config files it writes (~/.claude.json, project .mcp.json) can hold tokens and
# are NEVER committed. Re-running this restores the whole stack on a new machine.
#
# Trim or extend the lists below to match the plugins/servers you actually use.
# Idempotent: every install is a no-op if already present.
set -uo pipefail

echo "==> plugins (user scope)"
# <marketplace-repo>  <plugin@marketplace>  — add/remove freely.
add_plugin() { # add_plugin <marketplace-repo> <plugin@marketplace>
  local repo="$1" plugin="$2"
  claude plugin marketplace add "$repo" 2>/dev/null \
    || echo "ok     marketplace $repo already added"
  claude plugin install "$plugin" 2>/dev/null \
    || echo "ok     $plugin already installed"
}

add_plugin anthropics/claude-code               frontend-design@claude-code-plugins
add_plugin nextlevelbuilder/ui-ux-pro-max-skill ui-ux-pro-max@ui-ux-pro-max-skill
add_plugin anthropics/claude-plugins-official   superpowers@claude-plugins-official
add_plugin anthropics/claude-plugins-official   typescript-lsp@claude-plugins-official
add_plugin anthropics/skills                    document-skills@anthropic-agent-skills

echo "==> MCP servers (user scope, global)"
claude mcp add chrome-devtools --scope user npx chrome-devtools-mcp@latest 2>/dev/null \
  || echo "ok     chrome-devtools already registered"
claude mcp add shadcn --scope user npx shadcn@latest mcp 2>/dev/null \
  || echo "ok     shadcn already registered"

echo "Done. Restart Claude Code, then /mcp and /plugin to confirm they're active."
