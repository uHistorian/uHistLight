#!/usr/bin/env python3
"""uh_monitor - live terminal view of the systemd services whose name starts with "uh".

One line per service: status (green = running, red = failed, white = stopped
or disabled), last start time and last stop time.

Usage:
    ./uh_monitor.py                 # live view, refresh every 2 s, 'q' to quit
    ./uh_monitor.py -i 5            # refresh every 5 s
    ./uh_monitor.py --prefix uh     # change the name prefix
    ./uh_monitor.py --once          # print once and exit (colored text)

Notes:
  * Timestamps come from systemd (ActiveEnterTimestamp / InactiveEnterTimestamp)
    and are shown in the machine's local time. systemd keeps them in memory
    only, so they are empty after a reboot until the service starts/stops again.
  * No root needed: systemctl show/list-units work for normal users.
"""

import argparse
import curses
import subprocess
import time

PROPS = [
    "Id", "ActiveState", "SubState", "Result", "UnitFileState",
    "ActiveEnterTimestamp", "InactiveEnterTimestamp",
]

GREEN, RED, WHITE = "green", "red", "white"
ANSI = {GREEN: "\033[1;32m", RED: "\033[1;31m", WHITE: "\033[1;37m"}
ANSI_RESET = "\033[0m"


def run(cmd):
    """Run a command and return its stdout ('' on any failure)."""
    try:
        return subprocess.run(
            cmd, capture_output=True, text=True, timeout=10
        ).stdout
    except (OSError, subprocess.TimeoutExpired):
        return ""


def list_services(prefix):
    """Return the sorted names of all service units matching '<prefix>*',
    including unloaded/disabled ones (found via the unit files)."""
    pattern = f"{prefix}*.service"
    names = set()

    out = run(["systemctl", "list-units", "--type=service", "--all",
               "--plain", "--no-legend", "--no-pager", pattern])
    for line in out.splitlines():
        # Drop a leading status bullet (shown as a separate token on failures).
        parts = [t for t in line.split() if t not in ("●", "*", "○", "×")]
        if parts:
            names.add(parts[0])

    out = run(["systemctl", "list-unit-files", "--type=service",
               "--no-legend", "--no-pager", pattern])
    for line in out.splitlines():
        parts = line.split()
        if parts:
            names.add(parts[0])

    # Skip template units (foo@.service): they are not real instances.
    return sorted(n for n in names
                  if n.startswith(prefix) and not n.endswith("@.service"))


def read_properties(names):
    """Return {unit name: {property: value}} using a single systemctl call."""
    if not names:
        return {}
    out = run(["systemctl", "show", "--no-pager",
               "-p", ",".join(PROPS), *names])
    result = {}
    for block in out.strip().split("\n\n"):
        props = {}
        for line in block.splitlines():
            key, sep, value = line.partition("=")
            if sep:
                props[key] = value
        if "Id" in props:
            result[props["Id"]] = props
    return result


def fmt_ts(value):
    """'Wed 2026-12-02 16:00:00 EST' -> '2026-12-02 16:00:00' ('-' if empty)."""
    parts = value.split()
    if len(parts) >= 3 and parts[0] != "n/a":
        return f"{parts[1]} {parts[2]}"
    return "-"


def classify(p):
    """Return (color, label) for a service's properties."""
    active = p.get("ActiveState", "")
    sub = p.get("SubState", "")
    result = p.get("Result", "")

    if active == "failed":
        return RED, f"EN ERREUR ({result or sub})"
    if active == "activating" and sub == "auto-restart":
        return RED, f"EN ERREUR (redémarrage auto, {result})"
    if active in ("active", "reloading"):
        return GREEN, f"DÉMARRÉ ({sub})"
    if active in ("activating", "deactivating"):
        return WHITE, f"{active.upper()} ({sub})"
    if p.get("UnitFileState") in ("disabled", "masked", "masked-runtime"):
        return WHITE, "DÉSACTIVÉ"
    return WHITE, "ARRÊTÉ"


def collect(prefix):
    """Build the table rows: (name, color, status, last_start, last_stop)."""
    names = list_services(prefix)
    props = read_properties(names)
    rows = []
    for name in names:
        p = props.get(name, {})
        color, label = classify(p)
        rows.append((
            name.removesuffix(".service"),
            color,
            label,
            fmt_ts(p.get("ActiveEnterTimestamp", "")),
            fmt_ts(p.get("InactiveEnterTimestamp", "")),
        ))
    return rows


def layout(rows):
    """Column widths so that every service fits on a single line."""
    w_name = max([len("SERVICE")] + [len(r[0]) for r in rows])
    w_stat = max([len("STATUT")] + [len(r[2]) for r in rows])
    return w_name, w_stat, 19


def format_line(cols, widths):
    w_name, w_stat, w_ts = widths
    return (f"{cols[0]:<{w_name}}  {cols[1]:<{w_stat}}  "
            f"{cols[2]:<{w_ts}}  {cols[3]:<{w_ts}}")


def print_once(prefix):
    rows = collect(prefix)
    widths = layout(rows)
    print(format_line(("SERVICE", "STATUT", "DERNIER DÉMARRAGE",
                       "DERNIER ARRÊT"), widths))
    for name, color, status, start, stop in rows:
        line = format_line((name, status, start, stop), widths)
        print(f"{ANSI[color]}{line}{ANSI_RESET}")
    if not rows:
        print(f"Aucun service '{prefix}*' trouvé.")


def live(stdscr, prefix, interval):
    curses.curs_set(0)
    curses.start_color()
    try:
        curses.use_default_colors()
        bg = -1
    except curses.error:
        bg = curses.COLOR_BLACK
    curses.init_pair(1, curses.COLOR_GREEN, bg)
    curses.init_pair(2, curses.COLOR_RED, bg)
    curses.init_pair(3, curses.COLOR_WHITE, bg)
    attrs = {
        GREEN: curses.color_pair(1) | curses.A_BOLD,
        RED: curses.color_pair(2) | curses.A_BOLD,
        WHITE: curses.color_pair(3) | curses.A_BOLD,
    }
    header_attr = curses.color_pair(3) | curses.A_UNDERLINE

    stdscr.timeout(200)  # getch() wakes up 5x/s to catch keys and resizes
    rows, last_refresh, force = [], 0.0, True

    while True:
        now = time.monotonic()
        if force or now - last_refresh >= interval:
            rows = collect(prefix)
            last_refresh, force = now, False

        stdscr.erase()
        height, width = stdscr.getmaxyx()
        widths = layout(rows)

        def put(y, text, attr=0):
            if 0 <= y < height:
                try:
                    stdscr.addnstr(y, 0, text, max(width - 1, 0), attr)
                except curses.error:
                    pass

        put(0, f"Services {prefix}*  -  {time.strftime('%Y-%m-%d %H:%M:%S')}"
               f"  -  {len(rows)} service(s)", curses.A_BOLD)
        put(2, format_line(("SERVICE", "STATUT", "DERNIER DÉMARRAGE",
                            "DERNIER ARRÊT"), widths), header_attr)
        for i, (name, color, status, start, stop) in enumerate(rows):
            put(3 + i, format_line((name, status, start, stop), widths),
                attrs[color])
        if not rows:
            put(3, f"Aucun service '{prefix}*' trouvé.")
        put(height - 1, "q : quitter   r : rafraîchir", curses.A_DIM)
        stdscr.refresh()

        key = stdscr.getch()
        if key in (ord("q"), ord("Q"), 27):
            return
        if key in (ord("r"), ord("R")):
            force = True


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--prefix", default="uh",
                    help="service name prefix (default: uh)")
    ap.add_argument("-i", "--interval", type=float, default=2.0,
                    help="refresh interval in seconds (default: 2)")
    ap.add_argument("--once", action="store_true",
                    help="print once and exit")
    args = ap.parse_args()

    if args.once:
        print_once(args.prefix)
    else:
        try:
            curses.wrapper(live, args.prefix, max(args.interval, 0.5))
        except KeyboardInterrupt:
            pass


if __name__ == "__main__":
    main()
