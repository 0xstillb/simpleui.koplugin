# Private Fork Maintenance

This repository tracks immutable SimpleUI release tags and carries a deliberately small private delta. It is not an upstream contribution branch.

## Source-of-truth policy

- `main` is the latest adopted upstream release plus the private delta.
- Sync branches are named `sync/upstream-<version>` and start from `main`.
- Merge only an immutable upstream release tag. Do not routinely merge upstream's moving default branch.
- The `upstream` remote has a disabled push URL. Never change that in automation.
- Preserve the old fork history as ancestry with an `ours` merge only after the rebuilt fork passes every release gate. Do not reintroduce the old source tree.

## Patch ledger

| Capability | Classification | Owner/seam | Removal condition |
| --- | --- | --- | --- |
| GrimmLink shelf-sync event and cache refresh | `fork-adapter` | `fork/hooks.lua`, `fork/library_sync.lua` | GrimmLink and upstream expose equivalent refresh behavior |
| GrimmLink Quick Action discovery and instance resolution | `fork-adapter` | `fork/plugin_actions.lua`, two narrow Quick Actions hooks | GrimmLink or upstream exposes equivalent callable plugin actions |
| Library auto-refresh | `fork-adapter` | `fork/library_sync.lua` | upstream refreshes visible Library and Home reliably |
| v1.5 upgrade onboarding guard | `fork-adapter` | `fork/upgrade.lua`, one startup hook | upstream distinguishes upgrades from fresh installs without replacing the active preset |
| All Books, v1.5 Browse Library choice, and default Library route | `fork-core` | `fork/library_router.lua`, Library Browse and titlebar hooks, upstream flat view | upstream provides equivalent configurable routing and Browse Library choices |
| v1.5 digital clock typography and metrics | `fork-adapter` | `fork/clock_style.lua`, one Clock module hook | upstream provides the same optional legacy clock style |
| Scale-safe Recent Books geometry | `fork-adapter` | upstream grid text measurement and Recent Books cover-width cap in `engines/sui_book_grid.lua` | upstream prevents horizontal overlap at every supported scale |
| Thai text face selection | `fork-adapter` | `fork/font.lua`, three text call sites | upstream guarantees Thai fallback for these widgets |
| Rounded/shadowed mosaic covers | `fork-adapter` | `fork/cover_style.lua` for the legacy mosaic and upstream shadow controls for Home modules | upstream has the same configurable rendering |
| BrowseMeta/cache/New Books/translations/UI behavior already in 2.1 | `upstream-equivalent` | upstream files | keep upstream implementation; do not recreate old patches |
| Pre-2.1 merge-conflict resolutions and the original 14-commit replay | `obsolete` | old history/tag only | never reapply as a batch |
| Fork metadata, updater target, branding, CI and release gates | `fork-core` | metadata, updater, manifest, workflows | retained while this private distribution exists |

Every new delta must be added here and to `fork/manifest.json`. During each sync, prefer the new upstream implementation and delete any adapter whose behavior is now equivalent.

## Sync runbook

1. Fetch tags and verify the target tag resolves to the expected commit.
2. Create `sync/upstream-<version>` from `main`.
3. Merge that exact tag; do not use a moving branch name.
4. Resolve toward upstream by default. Reapply only behaviors still marked `fork-adapter` or `fork-core` above.
5. Update `_meta.lua` and `fork/manifest.json` with the upstream version, full commit, and fork revision.
6. Run `python scripts/validate_fork.py`, version tests, Lua syntax, locale validation, package validation, emulator tests, and the physical-device matrix below.
7. Merge the sync branch to `main` without rewriting published history.

Post-release upstream hotfixes require a separate branch and review. Record the exact commit and why waiting for the next tag was unsafe.

## Release gate

Automated gates cover Lua syntax, locales, deterministic POT output, metadata/version/tag consistency, delta allowlisting, and ZIP structure. A release candidate must additionally be signed off manually for:

- upgrade from `v1.5.0` with settings and user data preserved;
- Home, Library, Collections, and Folder Covers;
- GrimmLink add/delete and Quick Actions;
- All Books and the configured default Library route;
- Thai and mixed Thai/Latin text;
- suspend/resume, rotation, and e-ink rendering;
- OTA install and KOReader restart.

Release workflows consume an existing `v<upstream>-fork.<revision>` tag. They never create, move, or force-push tags.
