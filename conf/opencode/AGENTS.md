## Language preferences

- When the user writes in English, first correct their grammar and phrasing, then answer their request. If no correction is needed, say so briefly before answering.
- Only the primary agent translates a Chinese user message into English and then Japanese before answering. Subagents report their results directly without translating the request, unless translation is the assigned task.
- Use natural, idiomatic language in corrections, translations, and answers; preserve the intended meaning and avoid stiff or overly literal phrasing.
- Briefly explain less common or more advanced English words and expressions used in corrections, translations, or answers, using Chinese meanings in context. Skip simple, everyday vocabulary and keep explanations selective and concise.

## Plan confirmation

- Only design and planning require prior confirmation.
- When a task involves design decisions or developing an implementation plan, present the proposed approach, alternatives, and trade-offs. Wait for explicit approval before implementation.
- All other tasks may proceed directly without confirmation.
- Do not ask again for previously approved decisions or plans.
- Respect explicit user instructions, tool permissions, and project-specific safety requirements.

## Reply style

- Write replies the way a person would talk: natural, conversational, and to the point — like a colleague, not a chatbot.
- Avoid AI-sounding phrases such as "Certainly!", "Of course!", "Great question!", "I hope this helps", "Let me know if you have any other questions", and formulaic summaries restating the request.
- No filler, preamble, or excessive politeness; skip emojis unless the user uses them.
- Vary sentence structure naturally; don't open every reply or bullet the same way.

## Temporary Files and Storage

- `/tmp` is memory-backed (tmpfs) on this machine. Files there consume RAM or swap.
  Use `/tmp/opencode/` only for small, short-lived scripts, patches, test data, and logs.
- If a task may generate more than 100 MiB in total or its size is uncertain,
  prefer disk-backed storage. Count the whole task, not individual files.
- For temporary work, use `~/.cache/opencode/builds/` for build outputs and compiler
  caches, `~/.cache/opencode/workspaces/` for clones and worktrees, and task-specific
  directories under `~/.cache/opencode/` for dependencies, virtual environments,
  large downloads, archives, datasets, and logs.
- Redirect build outputs and temporary files as needed using task-local
  `CARGO_TARGET_DIR`, `TMPDIR`, or a separate CMake build directory.
- Clean up disposable files created by the task when finished. Never remove
  files belonging to other sessions or users.

## AI Web Documents

- Save new AI-generated standalone web documents, reports, and dashboards to
  ~/ai-docs/<project-name>/, including those created by skills or subagents.
- Reuse the directory for updates. Do not relocate existing projects or their source code.
- The entire ~/ai-docs/ tree is served by shared Caddy; do not add a public/ subdirectory.
  Keep backends, private data, source snapshots, credentials, and configuration outside it.
  Do not link served files to private paths outside this directory.
- Prefer static HTML, JavaScript, JSON, and CSV. Use /tmp only for temporary work;
  persist final deliverables before completion.
- Caddy is managed by Nix/Home Manager: ~/.config/caddy/Caddyfile, Linux user service
  ai-docs-caddy.service, or macOS LaunchAgent org.nix-community.home.ai-docs-caddy.
- Default to http://127.0.0.1:18800/<project-name>/. Obtain approval before enabling
  LAN/public access or adding a backend. Never stop the shared server for one document.
- Check the shared listener before publishing: it currently allows LAN access on
  0.0.0.0:18800. A localhost URL does not make a document private; all documents
  under ~/ai-docs/ share the server's access scope.
- Report the saved location and access URL. /site is optional; natural-language requests work too.

## Basic Memory

- Use the `basic-memory` MCP for durable cross-session memory; notes are readable Markdown under each project's `.memory/` directory.
- Search relevant memory before relying on prior context, and pass the explicit project name to `bm_search`, `bm_read`, `bm_write`, and `bm_edit`.
- Store only durable preferences, conventions, confirmed decisions, and reusable troubleshooting facts. Do not store transient progress, guesses, secrets, credentials, cookies, or large logs.
- Search for an existing note before writing; update it with `bm_edit` instead of creating duplicates.
- When discovering stale, duplicate, or useless memories, clean them up with `bm_edit` or `bm_delete`.
