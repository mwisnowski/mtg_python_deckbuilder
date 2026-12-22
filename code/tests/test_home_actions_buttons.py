import os
import importlib
import types
from starlette.testclient import TestClient


def load_app_with_env(**env: str) -> types.ModuleType:
    for key in (
        "SHOW_LOGS",
        "SHOW_DIAGNOSTICS",
        "SHOW_SETUP",
        "SHOW_COMMANDERS",
        "ENABLE_THEMES",
        "ENABLE_PWA",
        "ENABLE_PRESETS",
        "APP_VERSION",
        "THEME",
        "RANDOM_UI",
    ):
        os.environ.pop(key, None)
    for k, v in env.items():
        os.environ[k] = v
    import code.web.app as app_module
    importlib.reload(app_module)
    return app_module


def _login_as_admin(client, monkeypatch):
    """Authenticate *client* as the synthetic admin user via env-based credentials."""
    monkeypatch.setenv("ADMIN_USERNAME", "test_admin")
    monkeypatch.setenv("ADMIN_PASSWORD", "test_admin_pw")
    r = client.post(
        "/auth/login",
        data={"login": "test_admin", "password": "test_admin_pw"},
        follow_redirects=False,
    )
    assert r.status_code == 303


def test_home_actions_show_all_enabled_buttons(monkeypatch):
    app_module = load_app_with_env(
        SHOW_LOGS="1",
        SHOW_DIAGNOSTICS="1",
        SHOW_SETUP="1",
        SHOW_COMMANDERS="1",
        RANDOM_UI="1",
    )
    client = TestClient(app_module.app)
    _login_as_admin(client, monkeypatch)
    response = client.get("/")
    body = response.text
    assert 'href="/setup"' in body
    assert 'href="/commanders"' in body
    assert 'href="/random"' in body
    assert 'href="/diagnostics"' in body
    assert 'href="/logs"' in body


def test_home_actions_hides_disabled_sections():
    app_module = load_app_with_env(
        SHOW_LOGS="0",
        SHOW_DIAGNOSTICS="0",
        SHOW_SETUP="0",
        SHOW_COMMANDERS="0",
        RANDOM_UI="0",
    )
    client = TestClient(app_module.app)
    response = client.get("/")
    body = response.text
    assert 'href="/setup"' not in body
    assert 'href="/commanders"' not in body
    assert 'href="/random"' not in body
    assert 'href="/diagnostics"' not in body
    assert 'href="/logs"' not in body
