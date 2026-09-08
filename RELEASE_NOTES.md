# v2.7.1-fork.1

Fix GrimmLink Shelf Sync Quick Actions with KOReader HandlerSandbox plugin handlers.

Rebased on upstream SimpleUI tag `2.7.1` (`79dfd7e3bffb45c3072e1e50562cbe122644d1fe`).

Upstream 2.7.1 changes are retained, including the latest screen-engine, library, backup, and Quick Action improvements.

Upstream sync includes rotation repaint/cache fixes, the rolling 7-day reading average fix,
filename `p(n)` page-count fallback, reload/cover-transition flash fixes, PocketBook Home
button routing, and stale FileManager protection for folder Quick Actions. The collection
and TBR adapters also avoid destructive in-memory collection reloads.

Private fork delta retained:

- GrimmLink-aware Library and Home refresh adapters;
- GrimmLink Quick Actions for pending sync, connection testing, and shelf sync;
- All Books plus configurable default Library route;
- Thai font fallback for fork-touched text surfaces;
- v1.5-compatible digital clock typography and sizing;
- overlap-safe Recent Books layout across supported scale settings;
- fork cover styling adapter;
- fork-only updater target, metadata, validation, packaging, and release gates.

BrowseMeta, cache behavior, New Books, translations, and equivalent UI behavior otherwise remain based on upstream 2.7.1.
