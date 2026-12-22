# Archived tests

Files here are excluded from test collection (`norecursedirs = code/tests/archive` in
`pytest.ini`) but kept in git history rather than deleted, per
`logs/roadmaps/roadmap_41_test_suite_audit.md`.

## Restoring a file

```
git mv code/tests/archive/<file> code/tests/<file>
```

Then confirm it's still relevant (imports resolve, feature it covers still exists) before
re-enabling it in the default suite.

## Archived files

| File | Reason | Last touched before archiving |
|---|---|---|
| `test_theme_api_phase_e.py` | Phase-milestone-named one-off; all assertions gated by `@pytest.mark.skipif(not CATALOG_PATH.exists())`, no unique coverage beyond `test_theme_catalog_comprehensive.py`/`test_theme_validation_comprehensive.py` | 2026-02-20 |
| `test_step5_error_ctx.py` | Phase/step-named one-off from a since-completed refactor (`web: DRY Step 5 and alternatives`) | 2025-09-02 |
| `test_migration_compatibility.py` | Covers a one-time data-format migration (`feat: consolidate card data into optimized format`) that has long since completed | 2025-10-15 |
| `test_fast_theme_list_regression.py` | Single point-in-time regression snapshot from early preview/sampling work | 2025-09-23 |
