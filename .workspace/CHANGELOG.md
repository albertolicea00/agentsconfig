# Workspace Changelog

## 2026-12-22
- Added: `profiles/microtik/gen-vpn-bypass.sh`, `profiles/microtik/vpn-bypass.rsc` — generate and install a RouterOS sync script that keeps `profiles/vpn.json` `bypass-webs` outside the Surfshark tunnel (address-list based, tested on the router)
- Changed: `profiles/microtik/README.md` — document the VPN bypass mechanism, limits and rollback
- Added: `profiles/microtik/` — MikroTik hAP lite profile with the Surfshark IKEv2 RouterOS script and README, reconstructed from the 2026-12-19 Codex session (no secrets)

## 2026-11-20
- Changed: `README.md` — include `agents/skills-lock.json` tracked skills table and update `git/` area summary

## 2026-11-14
- Changed: `AGENTS.md`, `README.md` — simplify root directory tree and area summaries in favor of area READMEs.
- Added: `agents/` integration to root `Makefile`, `README.md`, and `AGENTS.md`.
- Added: Initial repository structure (`Makefile`, `README.md`, `AGENTS.md`, `CONTRIBUTING.md`, `SECURITY.md`, `UNLICENSE`, `TODO.md`, `credits`, `robots.txt`, `.gitignore`, `docs/.gitkeep`, `.workspace/.gitkeep`).
- Added: `ascii-art-text-light.png` and `ascii-art-text-dark.png` — normalized transparent theme banners from `ascii-art-text.png`.
