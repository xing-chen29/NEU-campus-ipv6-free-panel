#!/usr/bin/env python3
"""Lightweight runtime registry & sb-user.py compatibility bridge.

Allows `panel.*` submodules to be imported directly without circular imports
while transparently honoring monkeypatches applied either to `panel.<mod>`
or to the root `sb-user.py` compatibility shell.
"""

from __future__ import annotations

from types import ModuleType
from typing import Any, Iterable

_MODULES: dict[str, ModuleType] = {}
_SYMBOL_OWNER: dict[str, str] = {}
_COMPAT_GLOBALS: dict[str, Any] | None = None
_COMPAT_ORIGINALS: dict[str, Any] = {}


def register_module(name: str, module: ModuleType, symbols: Iterable[str]) -> None:
    """Register a panel submodule and the top-level symbols it owns."""
    _MODULES[name] = module
    for sym in symbols:
        _SYMBOL_OWNER[sym] = name


def bind_compat_globals(compat_globals: dict[str, Any]) -> None:
    """Bind the root sb-user.py globals dict so test monkeypatches propagate."""
    global _COMPAT_GLOBALS, _COMPAT_ORIGINALS
    _COMPAT_GLOBALS = compat_globals
    _COMPAT_ORIGINALS = {
        sym: compat_globals[sym]
        for sym in _SYMBOL_OWNER
        if sym in compat_globals
    }


def resolve(name: str) -> Any:
    """Resolve a symbol, preferring explicit overrides on sb-user.py."""
    if _COMPAT_GLOBALS is not None and name in _COMPAT_GLOBALS:
        val = _COMPAT_GLOBALS[name]
        if name not in _COMPAT_ORIGINALS or val is not _COMPAT_ORIGINALS[name]:
            return val
    owner = _SYMBOL_OWNER.get(name)
    if owner is None:
        raise AttributeError(f"panel._runtime has no registered symbol {name!r}")
    return getattr(_MODULES[owner], name)


def assign(name: str, value: Any) -> None:
    """Update a mutable module global and keep sb-user.py in sync."""
    owner = _SYMBOL_OWNER.get(name)
    if owner is None:
        raise AttributeError(f"panel._runtime has no registered symbol {name!r}")
    setattr(_MODULES[owner], name, value)
    if _COMPAT_GLOBALS is not None and name in _COMPAT_GLOBALS:
        _COMPAT_GLOBALS[name] = value
        _COMPAT_ORIGINALS[name] = value


class _RuntimeProxy:
    def __getattr__(self, name: str) -> Any:
        return resolve(name)

    def __setattr__(self, name: str, value: Any) -> None:
        assign(name, value)


rt = _RuntimeProxy()
