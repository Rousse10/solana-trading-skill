#!/bin/bash
# Solana Trading Skill — Install Script
# Part of the Solana AI Kit ecosystem

set -euo pipefail

SKILL_NAME="solana-trading-skill"
SKILL_SRC="$(cd "$(dirname "$0")" && pwd)"
SKILL_DEST="${1:-$HOME/.claude/skills/$SKILL_NAME}"

echo "🔧 Installing $SKILL_NAME to $SKILL_DEST"

# Create destination
mkdir -p "$SKILL_DEST/skill"
mkdir -p "$SKILL_DEST/agents"
mkdir -p "$SKILL_DEST/commands"

# Copy skill files
cp "$SKILL_SRC/SKILL.md" "$SKILL_DEST/"
cp "$SKILL_SRC/skill/"*.md "$SKILL_DEST/skill/"
cp "$SKILL_SRC/agents/"*.md "$SKILL_DEST/agents/" 2>/dev/null || true
cp "$SKILL_SRC/commands/"*.md "$SKILL_DEST/commands/" 2>/dev/null || true

# Create CLAUDE.md loader if not present
LOADER_FILE="$HOME/.claude/CLAUDE.md"
if [ ! -f "$LOADER_FILE" ]; then
    echo "Creating CLAUDE.md loader..."
    mkdir -p "$HOME/.claude"
    cat > "$LOADER_FILE" << 'EOF'
# Solana Development Environment

Loaded skills:
- solana-trading-skill — Trading bot framework, strategies, and deployment

Load a skill by asking:
- "Build a trading bot" → loads trading-framework.md
- "Create a scalping strategy" → loads strategy-templates.md
- "Set up risk management" → loads risk-management.md
EOF
    echo "✅ Created $LOADER_FILE"
fi

echo ""
echo "✅ $SKILL_NAME installed successfully!"
echo ""
echo "📁 Location: $SKILL_DEST"
echo ""
echo "📖 To load: ask Claude to 'build a Solana trading bot'"
echo ""
echo "⚙️  Requirements:"
echo "   - Python 3.10+"
echo "   - Helius or QuickNode RPC URL"
echo "   - Jupiter API (no API key needed)"
