#!/usr/bin/env python3
"""panel.telemetry — thread-safe in-memory metrics, access-stack window, and snapshot cache."""

from __future__ import annotations

import threading
import time
from typing import Dict, List, Optional, Set, Tuple

STACK_WINDOW_SECONDS = 60.0
ACTIVE_VIEWER_TTL_SECONDS = 12.0


class TelemetryState:
    """Thread-safe container replacing unlocked module-level telemetry globals."""

    def __init__(self) -> None:
        self._lock = threading.RLock()
        self._last_counters: Dict[int, Dict[str, int]] = {}
        self._last_seen: Set[Tuple[int, str]] = set()
        self._last_family_counters: Dict[int, Dict[str, int]] = {}
        self._last_family_ok: Set[str] = set()
        self._last_counter_read_mono: float = 0.0

        self._stack_prev_counters: Dict[int, Dict[str, int]] = {}
        self._stack_window: Dict[int, List[Tuple[float, int, int]]] = {}
        self._last_access_stack: Dict[int, str] = {}

        self._speed_sample: Optional[Tuple[float, Dict[int, int]]] = None
        self._last_speed_result: Optional[Tuple[Optional[int], Dict[int, Optional[int]]]] = None
        self._cpu_sample: Optional[Tuple[int, int]] = None

        self._last_viewer_poll_mono: float = 0.0
        self._config_version: int = 1

    # --- Versioning & active-viewer boost ---

    @property
    def config_version(self) -> int:
        with self._lock:
            return self._config_version

    def bump_config_version(self) -> int:
        with self._lock:
            self._config_version += 1
            return self._config_version

    def mark_viewer_poll(self, now: Optional[float] = None) -> None:
        moment = time.monotonic() if now is None else now
        with self._lock:
            self._last_viewer_poll_mono = moment

    def has_active_viewer(self, ttl_seconds: float = ACTIVE_VIEWER_TTL_SECONDS, now: Optional[float] = None) -> bool:
        moment = time.monotonic() if now is None else now
        with self._lock:
            return self._last_viewer_poll_mono > 0.0 and (moment - self._last_viewer_poll_mono) <= ttl_seconds

    # --- Firewall counters (atomic tuple) ---

    def record_counter_read(
        self,
        totals: Dict[int, Dict[str, int]],
        seen: Set[Tuple[int, str]],
        family_totals: Dict[int, Dict[str, int]],
        ok_families: Set[str],
        now: Optional[float] = None,
    ) -> None:
        moment = time.monotonic() if now is None else now
        with self._lock:
            self._last_counters = {uid: dict(vals) for uid, vals in totals.items()}
            self._last_seen = set(seen)
            self._last_family_counters = {uid: dict(vals) for uid, vals in family_totals.items()}
            self._last_family_ok = set(ok_families)
            self._last_counter_read_mono = moment

    def get_counter_snapshot(
        self,
    ) -> Tuple[Dict[int, Dict[str, int]], Set[Tuple[int, str]], Dict[int, Dict[str, int]], Set[str], float]:
        with self._lock:
            return (
                {uid: dict(vals) for uid, vals in self._last_counters.items()},
                set(self._last_seen),
                {uid: dict(vals) for uid, vals in self._last_family_counters.items()},
                set(self._last_family_ok),
                self._last_counter_read_mono,
            )

    def get_family_state(self) -> Tuple[Dict[int, Dict[str, int]], Set[str]]:
        with self._lock:
            return (
                {uid: dict(vals) for uid, vals in self._last_family_counters.items()},
                set(self._last_family_ok),
            )

    # --- Access-stack sliding window ---

    def update_access_stacks(
        self,
        family_counters: Dict[int, Dict[str, int]],
        user_ids: List[int],
        now: Optional[float] = None,
        window_seconds: float = STACK_WINDOW_SECONDS,
    ) -> None:
        moment = time.monotonic() if now is None else now
        cutoff = moment - window_seconds
        with self._lock:
            for uid in user_ids:
                cur = family_counters.get(uid, {"v4": 0, "v6": 0})
                cur_v4 = int(cur.get("v4", 0))
                cur_v6 = int(cur.get("v6", 0))
                prev = self._stack_prev_counters.get(uid)
                if prev is not None:
                    dv4 = cur_v4 - prev["v4"] if cur_v4 >= prev["v4"] else cur_v4
                    dv6 = cur_v6 - prev["v6"] if cur_v6 >= prev["v6"] else cur_v6
                else:
                    dv4 = 0
                    dv6 = 0
                self._stack_prev_counters[uid] = {"v4": cur_v4, "v6": cur_v6}
                entries = [item for item in self._stack_window.get(uid, []) if item[0] >= cutoff]
                if dv4 > 0 or dv6 > 0:
                    entries.append((moment, dv4, dv6))
                self._stack_window[uid] = entries
                sum_v4 = sum(item[1] for item in entries)
                sum_v6 = sum(item[2] for item in entries)
                if sum_v4 > 0 and sum_v6 > 0:
                    self._last_access_stack[uid] = "dual"
                elif sum_v6 > 0:
                    self._last_access_stack[uid] = "ipv6"
                elif sum_v4 > 0:
                    self._last_access_stack[uid] = "ipv4"

    def get_user_access_stack(
        self,
        user_id: int,
        now: Optional[float] = None,
        window_seconds: float = STACK_WINDOW_SECONDS,
    ) -> Tuple[str, str]:
        moment = time.monotonic() if now is None else now
        cutoff = moment - window_seconds
        with self._lock:
            entries = [item for item in self._stack_window.get(user_id, []) if item[0] >= cutoff]
            if user_id in self._stack_window:
                self._stack_window[user_id] = entries
            sum_v4 = sum(item[1] for item in entries)
            sum_v6 = sum(item[2] for item in entries)
            if sum_v4 > 0 and sum_v6 > 0:
                stack = "dual"
            elif sum_v6 > 0:
                stack = "ipv6"
            elif sum_v4 > 0:
                stack = "ipv4"
            else:
                stack = "idle"
            return stack, self._last_access_stack.get(user_id, "")

    def bind_access_stack_dicts(
        self,
        prev_counters: Dict[int, Dict[str, int]],
        window: Dict[int, List[Tuple[float, int, int]]],
        last_stack: Dict[int, str],
    ) -> None:
        with self._lock:
            if (
                self._stack_prev_counters is not prev_counters
                or self._stack_window is not window
                or self._last_access_stack is not last_stack
            ):
                self._stack_prev_counters = prev_counters
                self._stack_window = window
                self._last_access_stack = last_stack

    def reset_access_stacks(self) -> None:
        with self._lock:
            self._stack_prev_counters.clear()
            self._stack_window.clear()
            self._last_access_stack.clear()

    # --- Speed & CPU samplers ---

    def measure_speeds(
        self,
        totals_by_user: Dict[int, int],
        now: Optional[float] = None,
        *,
        hold_on_short: bool = False,
    ) -> Tuple[Optional[int], Dict[int, Optional[int]]]:
        moment = time.monotonic() if now is None else now
        per_user: Dict[int, Optional[int]] = {uid: None for uid in totals_by_user}
        total_bps: Optional[int] = None
        with self._lock:
            if self._speed_sample is not None:
                prev_at, prev = self._speed_sample
                elapsed = moment - prev_at
                if elapsed < 0.2:
                    if hold_on_short and self._last_speed_result is not None:
                        prev_total, prev_per = self._last_speed_result
                        return prev_total, {uid: prev_per.get(uid) for uid in totals_by_user}
                    return total_bps, per_user
                common = [uid for uid in totals_by_user if uid in prev]
                if common:
                    deltas = [max(0, totals_by_user[uid] - prev[uid]) for uid in common]
                    total_bps = int(sum(deltas) / elapsed)
                    for uid, delta in zip(common, deltas):
                        per_user[uid] = int(delta / elapsed)
                    self._last_speed_result = (total_bps, dict(per_user))
            self._speed_sample = (moment, dict(totals_by_user))
        return total_bps, per_user

    def reset_speed_sample(self) -> None:
        with self._lock:
            self._speed_sample = None
            self._last_speed_result = None

    def compute_cpu_percent(self, total: int, idle: int) -> Optional[float]:
        with self._lock:
            prev = self._cpu_sample
            self._cpu_sample = (total, idle)
        if prev is None:
            return None
        d_total = total - prev[0]
        d_idle = idle - prev[1]
        if d_total <= 0:
            return None
        return round(max(0.0, min(100.0, (1.0 - d_idle / d_total) * 100.0)), 1)

    def reset_cpu_sample(self) -> None:
        with self._lock:
            self._cpu_sample = None


state = TelemetryState()

__all__ = [
    "ACTIVE_VIEWER_TTL_SECONDS",
    "STACK_WINDOW_SECONDS",
    "TelemetryState",
    "state",
]
