#!/usr/bin/env python3
"""Zero-dependency ANSI terminal UI primitives for the admin console."""

from __future__ import annotations

import os
import sys
import unicodedata


def supports_color(stream: object = None) -> bool:
    target = sys.stdout if stream is None else stream
    if os.environ.get("NO_COLOR"):
        return False
    isatty = getattr(target, "isatty", None)
    return bool(callable(isatty) and isatty())


def style(text: str, code: str, *, color: bool | None = None) -> str:
    use_color = supports_color() if color is None else color
    if not use_color or not code:
        return text
    return f"\033[{code}m{text}\033[0m"


def bold(text: str, *, color: bool | None = None) -> str:
    return style(text, "1", color=color)


def dim(text: str, *, color: bool | None = None) -> str:
    return style(text, "2", color=color)


def green(text: str, *, color: bool | None = None) -> str:
    return style(text, "32", color=color)


def yellow(text: str, *, color: bool | None = None) -> str:
    return style(text, "33", color=color)


def red(text: str, *, color: bool | None = None) -> str:
    return style(text, "31", color=color)


def cyan(text: str, *, color: bool | None = None) -> str:
    return style(text, "36", color=color)


def display_width(text: str) -> int:
    width = 0
    for ch in text:
        if unicodedata.combining(ch):
            continue
        if unicodedata.east_asian_width(ch) in ("W", "F"):
            width += 2
        else:
            width += 1
    return width


def pad_cell(text: str, target_width: int, align: str = "left") -> str:
    cur = display_width(text)
    if cur >= target_width:
        return text
    pad = " " * (target_width - cur)
    if align == "right":
        return pad + text
    return text + pad


def clear_screen() -> None:
    if supports_color():
        sys.stdout.write("\033[2J\033[H")
        sys.stdout.flush()


def rule_line(width: int = 68, char: str = "─") -> str:
    return char * max(10, width)


def draw_header(title: str, subtitle: str = "", width: int = 68) -> str:
    lines = [
        rule_line(width, "═"),
        bold(f"  {title}"),
    ]
    if subtitle:
        lines.append(dim(f"  {subtitle}"))
    lines.append(rule_line(width, "─"))
    return "\n".join(lines)


def draw_table(
    headers: list[str],
    rows: list[list[str]],
    aligns: list[str] | None = None,
) -> str:
    cols = len(headers)
    col_aligns = aligns if (aligns and len(aligns) == cols) else ["left"] * cols
    widths = [display_width(h) for h in headers]
    for row in rows:
        for i in range(min(cols, len(row))):
            w = display_width(row[i])
            if w > widths[i]:
                widths[i] = w

    out: list[str] = []
    head_line = "  ".join(pad_cell(headers[i], widths[i], col_aligns[i]) for i in range(cols))
    sep_line = "  ".join("─" * widths[i] for i in range(cols))
    out.append(bold(head_line))
    out.append(dim(sep_line))
    for row in rows:
        padded = [
            pad_cell(row[i] if i < len(row) else "", widths[i], col_aligns[i])
            for i in range(cols)
        ]
        out.append("  ".join(padded))
    return "\n".join(out)


def badge_state(ok: bool, ok_text: str = "正常", fail_text: str = "异常") -> str:
    return green(f"[{ok_text}]") if ok else red(f"[{fail_text}]")


def prompt_text(label: str, default: str = "") -> str:
    suffix = f" [{default}]" if default else ""
    try:
        raw = input(f"{label}{suffix}：").strip()
    except (EOFError, KeyboardInterrupt):
        return ""
    return raw if raw else default


def prompt_confirm(label: str, default_yes: bool = False) -> bool:
    hint = "[Y/n]" if default_yes else "[y/N]"
    try:
        raw = input(f"{label} {hint}：").strip().lower()
    except (EOFError, KeyboardInterrupt):
        return False
    if not raw:
        return default_yes
    return raw in ("y", "yes")


def pause(message: str = "按回车返回上级菜单…") -> None:
    try:
        input(f"\n{dim(message)}")
    except (EOFError, KeyboardInterrupt):
        pass


__all__ = [
    "supports_color",
    "style",
    "bold",
    "dim",
    "green",
    "yellow",
    "red",
    "cyan",
    "display_width",
    "pad_cell",
    "clear_screen",
    "rule_line",
    "draw_header",
    "draw_table",
    "badge_state",
    "prompt_text",
    "prompt_confirm",
    "pause",
]
