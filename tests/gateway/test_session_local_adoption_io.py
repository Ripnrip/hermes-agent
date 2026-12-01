"""Boot receipt discovery and catch-up checks must leave the owner loop responsive."""
import contextvars
import threading
from types import SimpleNamespace

import pytest


@pytest.mark.asyncio
async def test_boot_receipt_reads_run_off_owner_loop_with_profile_context(monkeypatch):
    from gateway import session_local_adoption as adoption
    from gateway import session_local_recovery as recovery

    owner = threading.get_ident()
    profile = contextvars.ContextVar('test_profile', default='wrong-profile')
    token = profile.set('served-profile')
    seen = []

    def read_ids(authority):
        assert threading.get_ident() != owner, 'receipt scan blocked the owner loop'
        assert profile.get() == 'served-profile'
        return ['local-one']

    def due(authority, sid):
        assert threading.get_ident() != owner, 'receipt validation blocked the owner loop'
        assert profile.get() == 'served-profile'
        seen.append(sid)
        return None

    monkeypatch.setattr(recovery, 'local_receipt_ids', read_ids)
    monkeypatch.setattr(adoption, '_due', due)
    try:
        await adoption.adopt_local_compressions(SimpleNamespace())
    finally:
        profile.reset(token)
    assert seen == ['local-one']
