"""Pytest configuration and sys.path adjustments for local runs."""

# Ensure package imports resolve when running tests directly
import os
import sys
import pytest

# CODE_DIR is two levels up from this file (code/tests/conftest.py -> code/); REPO_ROOT is one more level up.
CODE_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REPO_ROOT = os.path.dirname(CODE_DIR)

# Add the repo root and the 'code' package directory to sys.path if missing
for p in (REPO_ROOT, CODE_DIR):
    if p not in sys.path:
        sys.path.insert(0, p)


@pytest.fixture(autouse=True)
def ensure_test_environment():
    """Automatically ensure test environment is set up correctly for all tests."""
    # Save original environment
    original_env = os.environ.copy()
    
    # Set up test-friendly environment variables
    os.environ['ALLOW_MUST_HAVES'] = '1'  # Enable feature for tests
    # Otherwise routes show the "refresh setup" prompt once local card data is a week old
    os.environ['WEB_AUTO_REFRESH_DAYS'] = '0'
    
    yield
    
    # Restore original environment
    os.environ.clear()
    os.environ.update(original_env)


_THEME_LIST_JSON = os.path.join(REPO_ROOT, 'config', 'themes', 'theme_list.json')
_CATALOG_DIR = os.path.join(REPO_ROOT, 'config', 'themes', 'catalog')
_theme_list_snapshot: dict = {}
_catalog_snapshot: dict = {}
_catalog_fingerprint: dict = {}


def _snapshot_catalog_dir() -> dict:
    """Read all catalog/*.yml files into a {filename: bytes} map."""
    snap = {}
    if os.path.isdir(_CATALOG_DIR):
        for name in os.listdir(_CATALOG_DIR):
            if name.endswith('.yml'):
                with open(os.path.join(_CATALOG_DIR, name), 'rb') as f:
                    snap[name] = f.read()
    return snap


def _catalog_dir_fingerprint() -> tuple:
    """Cheap (count, total_mtime_ns) check to avoid reading every file after every test."""
    if not os.path.isdir(_CATALOG_DIR):
        return (0, 0)
    total_mtime = 0
    count = 0
    for name in os.listdir(_CATALOG_DIR):
        if name.endswith('.yml'):
            count += 1
            total_mtime += os.stat(os.path.join(_CATALOG_DIR, name)).st_mtime_ns
    return (count, total_mtime)


def pytest_configure(config):
    """Snapshot config/themes/theme_list.json and config/themes/catalog/*.yml
    before collection starts.

    Collection imports every test module (running their module-level code)
    before any test function runs; some modules' import-time side effects (or
    later, in-test subprocess calls to build_theme_catalog.py /
    export_themes_to_yaml.py) can mutate these real, committed/local-staged
    files. Snapshotting here (not lazily in a fixture) ensures we capture the
    true pre-collection state, not an already-mutated one.
    """
    if os.path.exists(_THEME_LIST_JSON):
        with open(_THEME_LIST_JSON, 'rb') as f:
            _theme_list_snapshot['content'] = f.read()
        _theme_list_snapshot['mtime'] = os.path.getmtime(_THEME_LIST_JSON)
    _catalog_snapshot.update(_snapshot_catalog_dir())
    _catalog_fingerprint['value'] = _catalog_dir_fingerprint()


@pytest.fixture(autouse=True)
def _protect_theme_list_json(request):
    """Guard against tests that rebuild config/themes/theme_list.json (a real,
    committed file, not a tmp copy) or regenerate config/themes/catalog/*.yml
    (local-staged editorial data, e.g. metadata_info stamped by
    backfill_editorial_fields.py) in place without restoring them (e.g.
    test_synergy_pairs_and_metadata_info.py, test_theme_catalog_comprehensive.py).
    In an environment without a fully tagged card database (e.g. CI), such a
    rebuild can truncate the catalog, produce empty example_cards, or strip
    metadata_info from the yaml files, which would otherwise leak into every
    later test that loads the catalog via theme_catalog_loader.load_index()
    (which caches it in-process for the rest of the session).
    """
    yield
    _restore_theme_list_json_if_changed()
    _restore_catalog_dir_if_changed()


def _restore_theme_list_json_if_changed() -> None:
    if 'content' not in _theme_list_snapshot:
        return
    try:
        current_size = os.path.getsize(_THEME_LIST_JSON)
    except OSError:
        return
    if current_size != len(_theme_list_snapshot['content']):
        with open(_THEME_LIST_JSON, 'wb') as f:
            f.write(_theme_list_snapshot['content'])
        os.utime(_THEME_LIST_JSON, (_theme_list_snapshot['mtime'], _theme_list_snapshot['mtime']))
        try:
            from web.services import theme_catalog_loader
            theme_catalog_loader._CACHE.clear()
            theme_catalog_loader._FILTER_CACHE.clear()
        except Exception:
            pass


def _restore_catalog_dir_if_changed() -> None:
    if not _catalog_snapshot:
        return
    if _catalog_dir_fingerprint() == _catalog_fingerprint.get('value'):
        return
    current = _snapshot_catalog_dir()
    if current == _catalog_snapshot:
        return
    if os.path.isdir(_CATALOG_DIR):
        for name in os.listdir(_CATALOG_DIR):
            if name.endswith('.yml') and name not in _catalog_snapshot:
                os.remove(os.path.join(_CATALOG_DIR, name))
    else:
        os.makedirs(_CATALOG_DIR, exist_ok=True)
    for name, content in _catalog_snapshot.items():
        path = os.path.join(_CATALOG_DIR, name)
        if current.get(name) != content:
            with open(path, 'wb') as f:
                f.write(content)
    _catalog_fingerprint['value'] = _catalog_dir_fingerprint()
    try:
        from web.services import theme_catalog_loader
        theme_catalog_loader._CACHE.clear()
        theme_catalog_loader._FILTER_CACHE.clear()
    except Exception:
        pass
