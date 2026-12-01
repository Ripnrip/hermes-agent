"""The Slack adapter must give AsyncApp an explicit ``name`` so slack_bolt never walks the stack.

slack_bolt's ``AsyncApp.__init__`` computes ``self._name = name or inspect.stack()[1].filename``.
When ``name`` is omitted, ``inspect.stack()`` walks every frame and calls ``inspect.getsourcefile``
-> ``genericpath.exists`` on each — synchronous filesystem I/O ON the gateway event loop. Under the
disk contention this fleet runs under (large state.db / otel store), that stalls the loop for
minutes; the liveness watchdog misses three probes and hard-exits 75, so launchd respawns into the
same stall and the gateway crash-loops. While it loops, ``:8642`` never serves and the Clawket
bridge stays ``api=down`` — the mobile chat path is dead even though pairing looks green.

Passing an explicit ``name`` short-circuits the ``name or inspect.stack()`` expression, so the
frame walk never happens. These tests pin both the mechanism and the adapter's call site.
"""

import inspect
from unittest.mock import AsyncMock, MagicMock, patch

import pytest

from gateway.config import PlatformConfig
from plugins.platforms.slack import adapter as slack_adapter
from plugins.platforms.slack.adapter import SlackAdapter


def test_asyncapp_explicit_name_skips_inspect_stack():
    """Real slack_bolt: an explicit name must not trigger the frame walk; omitting it must."""
    import sys

    from slack_bolt import async_app as bolt_reexport

    # AsyncApp is re-exported; ``inspect`` lives in the defining module (slack_bolt.app.async_app).
    bolt_async_app = sys.modules[bolt_reexport.AsyncApp.__module__]

    with patch.object(bolt_async_app.inspect, "stack", side_effect=AssertionError("inspect.stack walked")):
        # The fix: a truthy name short-circuits ``name or inspect.stack()``.
        app = bolt_async_app.AsyncApp(name="hermes-slack", token="xoxb-fake")
        assert app._name == "hermes-slack"

        # Negative control: without a name the constructor DOES walk the stack — this is the
        # exact call that stalls the loop, and proves the guard above detects its return.
        with pytest.raises(AssertionError, match="inspect.stack walked"):
            bolt_async_app.AsyncApp(token="xoxb-fake")


@pytest.mark.asyncio
async def test_slack_adapter_passes_explicit_name_to_asyncapp():
    """connect() must construct AsyncApp with a non-empty name (guards the call site)."""
    a = SlackAdapter(PlatformConfig(enabled=True, token="xoxb-fake"))

    spy = MagicMock(name="AsyncAppSpy")
    spy.return_value.client = MagicMock()

    with patch.object(slack_adapter, "AsyncApp", spy), \
         patch.object(slack_adapter, "_get_scoped_secret", return_value="xapp-fake"), \
         patch.object(slack_adapter, "_resolve_slack_proxy_url", return_value=None), \
         patch.object(slack_adapter, "_load_slack_bot_tokens", return_value=["xoxb-fake"]), \
         patch.object(slack_adapter, "_apply_slack_proxy", lambda *a, **k: None), \
         patch.object(a, "_acquire_platform_lock", return_value=True), \
         patch.object(a, "_release_platform_lock", lambda *a, **k: None), \
         patch.object(a, "_cancel_socket_watchdog", AsyncMock()), \
         patch.object(a, "_stop_socket_mode_handler", AsyncMock()), \
         patch.object(a, "_close_workspace_clients", AsyncMock()), \
         patch.object(a, "_new_web_client", return_value=MagicMock()), \
         patch.object(a, "_authenticate_workspace", AsyncMock()), \
         patch.object(a, "_register_bolt_handlers", lambda *a, **k: None), \
         patch.object(a, "_start_socket_mode_handler", lambda *a, **k: None), \
         patch.object(a, "_ensure_socket_watchdog", lambda *a, **k: None), \
         patch.object(a, "_hint_allow_bots", lambda *a, **k: None):
        await a.connect()

    assert spy.call_count == 1
    name = spy.call_args.kwargs.get("name")
    assert isinstance(name, str) and name.strip(), (
        "AsyncApp must be constructed with an explicit name= so slack_bolt skips inspect.stack(); "
        f"got name={name!r}")