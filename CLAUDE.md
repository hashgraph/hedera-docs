# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

@AGENTS.md

## Claude Code only

- Edit shared rules in `AGENTS.md`, not here.
- Do not add the default "Generated with Claude Code" footer to PR descriptions. (The `Co-Authored-By` rule is under Commit rules in `AGENTS.md`.)
- After Edit/Write, `.claude/scripts/post-edit-check.sh` runs as a PostToolUse hook (configured in `.claude/settings.json`): it validates `.json` files such as `docs.json` and checks `.mdx` files for duplicate imports outside code fences. A failure comes back as a blocking error; fix the file it names.
- The hook only fires on Edit and Write. Edits made through Bash skip it, so run `node .github/scripts/check-mdx-compiles.js <file>` yourself after them.
- Prefer Edit over Write for existing `.mdx` files: Edit keeps CRLF line endings, while Write replaces the whole file with the line endings of the text you pass.
