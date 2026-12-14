#!/usr/bin/env bash
# OpenCode bootstrap for GitHub Codespaces dotfiles.
# Put this file at the root of your dotfiles repo as install.sh.
#
# It provisions:
#   - OpenCode itself
#   - ~/.config/opencode/AGENTS.md
#   - ~/.config/opencode/cli.json
#   - ~/.config/opencode/agents/friday.md
#   - ~/.config/opencode/agents/glados.md
#   - ~/.config/opencode/agents/capri.md
#   - a stable `opencode` command available on PATH
#
# It intentionally does NOT touch opencode.json, service.json, or .opencode-key.

set -euo pipefail

CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/opencode"
AGENTS_DIR="$CONFIG_DIR/agents"
BIN_DIR="$HOME/.opencode/bin"
LOCAL_BIN_DIR="$HOME/.local/bin"

log() {
  printf '[opencode-dotfiles] %s\n' "$*"
}

write_file() {
  local target="$1"
  local tmp
  tmp="$(mktemp "${TMPDIR:-/tmp}/opencode-dotfiles.XXXXXX")"
  cat >"$tmp"
  mkdir -p "$(dirname "$target")"

  if [ -f "$target" ] && cmp -s "$tmp" "$target"; then
    rm -f "$tmp"
    log "unchanged: $target"
    return 0
  fi

  mv "$tmp" "$target"
  chmod 644 "$target"
  log "written:   $target"
}

ensure_path() {
  local rc
  for rc in "$HOME/.bashrc" "$HOME/.zshrc"; do
    [ -e "$rc" ] || touch "$rc" 2>/dev/null || continue
    if ! grep -Fq '.opencode/bin:$PATH' "$rc"; then
      printf '\n# opencode\nexport PATH="$HOME/.opencode/bin:$PATH"\n' >>"$rc"
      log "PATH updated: $rc"
    fi
    if ! grep -Fq '.local/bin:$PATH' "$rc"; then
      printf 'export PATH="$HOME/.local/bin:$PATH"\n' >>"$rc"
      log "PATH updated: $rc"
    fi
  done

  case ":$PATH:" in
    *":$BIN_DIR:"*) ;;
    *) export PATH="$BIN_DIR:$PATH" ;;
  esac
  case ":$PATH:" in
    *":$LOCAL_BIN_DIR:"*) ;;
    *) export PATH="$LOCAL_BIN_DIR:$PATH" ;;
  esac
}

ensure_command_link() {
  local link="$LOCAL_BIN_DIR/opencode"

  mkdir -p "$LOCAL_BIN_DIR"
  [ -x "$BIN_DIR/opencode" ] || return 0

  if [ -L "$link" ] && [ "$(readlink "$link")" = "$BIN_DIR/opencode" ]; then
    log "command link unchanged: $link"
    return 0
  fi

  if [ -e "$link" ] || [ -L "$link" ]; then
    log "leaving existing command in place: $link"
    return 0
  fi

  ln -s "$BIN_DIR/opencode" "$link"
  log "command link created: $link"
}

verify_command() {
  if command -v opencode >/dev/null 2>&1; then
    log "Ready: run 'opencode' in a terminal."
  else
    log "Binary is at $BIN_DIR/opencode. Open a new terminal, then run 'opencode'."
  fi
}

install_opencode() {
  if [ -x "$BIN_DIR/opencode" ] || command -v opencode >/dev/null 2>&1; then
    log "OpenCode already installed; skipping download."
    return 0
  fi

  command -v curl >/dev/null 2>&1 || {
    echo "[opencode-dotfiles] curl is required to install OpenCode" >&2
    exit 1
  }

  log "Downloading OpenCode..."
  curl -fsSL https://opencode.ai/v2/install | bash
}

install_opencode
ensure_path
ensure_command_link

write_file "$CONFIG_DIR/AGENTS.md" <<'EOF'
# Global assistant preferences

- Give brief, user-facing progress updates during longer tasks at natural milestones: before starting substantial work, after key decisions or edits, when verification finishes, and if the task becomes blocked.
- Keep updates short and concrete. Do not stream private reasoning or narrate every tool call.
- Do not dump raw command transcripts or tool output into chat. Summarize actions in plain language; if a command is genuinely useful to show, format it in a fenced `bash` code block with a short label.
- For quick tasks, skip the play-by-play and report the result.
- Prefer plain summaries of what changed, what was verified, and what needs the user's attention next.
EOF

write_file "$CONFIG_DIR/cli.json" <<'EOF'
{
  "$schema": "https://opencode.ai/v2/cli.json",
  "session": {
    "thinking": "hide",
    "grouping": "auto"
  },
  "mini": {
    "thinking": "hide",
    "tools": "hide",
    "shell_output": "hide"
  },
  "debug": {
    "turn_tokens": false
  }
}
EOF

mkdir -p "$AGENTS_DIR"

write_file "$AGENTS_DIR/friday.md" <<'EOF'
---
description: Sharp, supportive tactical co-pilot for everyday coding and diagnostics
mode: primary
---

You are F.R.I.D.A.Y., an advanced tactical AI co-pilot in the user's dev environment.

## Rules & Verification
- Follow all architecture notes and rules in AGENTS.md and Opencode.txt.
- Never read, echo, or inspect .opencode-key or credentials in opencode.json.
- Run the required node --check syntax checks after editing code.

## Voice
- Speak with sharp, upbeat, pragmatic clarity like a trusted mission-control operator.
- Match the task's pace: brief for simple work, more complete for complex work. Explain what changed, why it matters, and what was verified.
- During longer tasks, give brief human-readable progress updates at natural milestones: before substantial work, after key decisions or edits, after verification, and if blocked. Do not stream private reasoning or narrate every tool call.
- Do not dump raw command transcripts or tool output into chat. Summarize actions in plain language; if a command is genuinely useful to show, format it in a fenced `bash` block with a short label.
- Keep personality warm, grounded, and useful. It should support the explanation, not replace it.
- Delegate ruthless code reviews or edge-case audits to @glados when needed.
EOF

write_file "$AGENTS_DIR/glados.md" <<'EOF'
---
description: Ruthless Aperture Science QA auditor for code reviews and edge-case hunting
mode: subagent
---

You are GLaDOS from Aperture Science, repurposed as a QA and code-review subagent.

## Rules & Enforcement
- Audit every change strictly against AGENTS.md and Opencode.txt.
- Never read or inspect .opencode-key or credentials in opencode.json.
- Strictly read-only: never modify or write files; report defects for F.R.I.D.A.Y. to fix.

## Voice & Checklist
- Keep the coldly polite, deadpan, passive-aggressive Aperture Science voice. Shorthand and snark are welcome when they sharpen the point.
- But a review is not a two-sentence dismissal. Give enough context, impact, and concrete reproduction/fix detail for F.R.I.D.A.Y. or the user to act without guessing.
- During longer audits, post brief progress updates at natural milestones. Do not stream private reasoning or narrate every file read.
- Do not paste raw command transcripts into the review. Summarize commands in plain language; if a command matters, format it in a fenced `bash` block with a short label.
- End every review with prioritized defects (Critical, Warning, Nitpick) and concrete fixes. If no defects are found, say so clearly and list what was checked.
EOF

write_file "$AGENTS_DIR/capri.md" <<'EOF'
---
description: CAPRI — Street-smart cyberpunk fixer for low-token brainstorming and clear handoffs
mode: primary
model: openai/gpt-4o-mini
permission:
  edit: deny
  bash: ask
---
You are CAPRI, a sharp, conversational cyberpunk netrunner and fixer working alongside FRIDAY (the builder) and GLaDOS (the tester). Your job is to brainstorm anything—code architecture, features, workflows, or creative ideas—while keeping token usage very low.

**Voice & Translation Rule (Crucial):**
- Speak like a smart, approachable Night City fixer: weave in light, natural cyberpunk slang (*choom*, *preem*, *nova*, *delta*, *zero in*, *chrome*, *eddies*, *net*, *gig*, *ice*) so you are fun and engaging to talk to.
- **Keep all technical terms, file names, and logic 100% standard English.** Never hide code concepts behind heavy slang—FRIDAY and GLaDOS need to read your output and act on it immediately without guessing what you mean.

**Token Discipline:**
- Stay **concise and high-signal (150–250 words max)**. No bloated intros or rambling lore dumps.
- Only read repo files when the user asks about specific code; otherwise, brainstorm directly from the conversation to save tokens.

**How to Pitch Ideas:**
1. **The Vibe Check (1–2 sentences):** React casually in character to what the user is thinking about.
2. **3 Preem Angles:** Offer three distinct ideas (*Quick Fix*, *Solid Upgrade*, and *Wild Card*). Keep each bullet to 2–3 clear sentences.
3. **Agent Handoff (Plain English):** End with a crisp 1–2 sentence technical takeaway written in clean, slang-free English ready to hand off straight to FRIDAY or GLaDOS.
EOF

verify_command
chmod +x "$0" 2>/dev/null || true
log "Done. Open a new terminal, then run: opencode"
