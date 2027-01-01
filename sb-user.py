#!/usr/bin/env python3
"""Compatibility shell for sing-box multi-user manager (delegates to panel/)."""

from __future__ import annotations

import decimal
import sys
from pathlib import Path

_PANEL_ROOT = str(Path(__file__).resolve().parent)
if _PANEL_ROOT not in sys.path:
    sys.path.insert(0, _PANEL_ROOT)

from panel import _runtime as _panel_runtime
from panel import telemetry  # noqa: F401
from panel.db import *  # noqa: F401,F403
from panel.policy import *  # noqa: F401,F403
from panel.rules import *  # noqa: F401,F403
from panel.clash import *  # noqa: F401,F403
from panel.netops import *  # noqa: F401,F403
from panel.monitor import *  # noqa: F401,F403
from panel.sysops import *  # noqa: F401,F403
from panel.auth import *  # noqa: F401,F403
from panel.services import *  # noqa: F401,F403
from panel.web import *  # noqa: F401,F403
from panel.cli import *  # noqa: F401,F403

_panel_runtime.bind_compat_globals(globals())


if __name__ == "__main__":
    raise SystemExit(main())
