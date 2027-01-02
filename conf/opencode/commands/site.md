---
description: Manage AI-generated web documents
---

Manage AI web documents: $ARGUMENTS

- No arguments or "list": list document projects under ~/ai-docs/.
- "status": inspect the selected document and the shared Caddy service.
- "publish": verify that the project contains only intended static content, then
  check http://127.0.0.1:18800/<project-name>/. Start Caddy if necessary; no config
  change or reload is needed just to add or update a document directory.
- "stop": clarify whether the request concerns one document or the shared server.
  Do not stop all documents when only one should be disabled; do not delete files.

Caddy is installed by Homebrew; `bash build.sh services install` manages ~/.config/caddy/Caddyfile.
On Linux and macOS, use `bash build.sh services status ai-docs-caddy` in dotfiles
to check the Brew service. `bash build.sh services start ai-docs-caddy` links
the Caddyfile and starts it. If a legacy service is already serving the site,
leave it running; don't switch service managers when publishing a document.

Check configuration, existing services, and ports before changes. Do not move
legacy sites or disrupt other documents. Validate Caddy configuration before a
reload and verify access afterward. LAN/public access and backends require approval.
If sudo is required, ask the user to run the command in their terminal.
