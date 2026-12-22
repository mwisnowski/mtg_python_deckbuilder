# MTG Python Deckbuilder

## [Unreleased]
_Thanks to [@scs03004](https://github.com/scs03004) for the new `CSP_UPGRADE_INSECURE_REQUESTS` setting and the Owned Library, protection spell, cache download, and `docker run` fixes ([#109](https://github.com/mwisnowski/mtg_python_deckbuilder/pull/109))._

### Added
- New `CSP_UPGRADE_INSECURE_REQUESTS` setting (on by default). Set it to `0` if you serve the app over plain HTTP on a hostname and pages load unstyled.

### Changed
- Dev/CI: cleaned up the automated test suite (archived stale tests, marked local-server-only tests as manual, expanded what CI checks before passing, fixed the last few failing tests).
- Dev: pinned `pandas` below version 3.0 to avoid silently picking up a breaking release on a fresh install.

### Fixed
- Owned Library: cards with commas in their names (e.g. "Atraxa, Praetors' Voice") can now be removed, and the page keeps working after a removal.
- Deck building: protection spell selection no longer fails and falls back to the full card pool in Docker images.
- Docker: missing card data caches now download correctly on startup.
- Docs: `docker run` examples now keep user accounts when the container is recreated.
- Decks: viewing another user's private deck now consistently returns the same "not found" response as a truly missing deck, instead of a different error that could hint the deck exists.
- Deck Import: merging two partner commanders' color identity/theme tags during import could raise an error on newer pandas versions, breaking the import entirely.

### Removed
_No unreleased changes yet_

### Security
_No unreleased changes yet_