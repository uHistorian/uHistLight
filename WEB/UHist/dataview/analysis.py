"""
Pure-Python helpers for Dataview (no database, no Django): data gaps and statistics.

A "point" is a tuple (x, y) where x is a timestamp in milliseconds (the same
convention as the chart) and y is a float or None.
"""
import math
import statistics

# A gap is a time between two consecutive points greater than GAP_FACTOR times
# the median time between points of the same tag.
GAP_FACTOR = 3


def state_label(states, value):
    """
    Label of a digital-set value, or None when the tag has no digital set or the
    value has no label.  `states` is {int: label}; `value` is a float/int/None.
    A value with a fractional part never has a label.
    """
    if not states or value is None or value != int(value):
        return None
    return states.get(int(value))


def analyse(points, draw_gaps=True, factor=GAP_FACTOR):
    """
    Prepare one tag for the chart and compute its statistics.

    Returns a dict:
      data      list of [x, y]; a [x, None] is inserted at each gap so that
                the line is not drawn across it
      isolated  list of [x, y] for points that have no neighbour on either side
                (the line cannot show them; the chart draws a marker instead)
      stats     dict of statistics (see below)
      gap_ms    gap threshold in ms (0 when it cannot be computed)
    """
    valid = [(x, y) for x, y in points if y is not None]

    deltas = [b[0] - a[0] for a, b in zip(valid, valid[1:]) if b[0] > a[0]]
    median_dt = statistics.median(deltas) if deltas else 0
    gap_ms = median_dt * factor if (median_dt > 0 and factor > 0) else 0

    data = []
    gap_count = 0
    prev_x = None  # x of the previous real point, None after a NULL value
    for x, y in points:
        if y is None:
            data.append([x, None])
            prev_x = None
            continue
        if prev_x is not None and gap_ms and x - prev_x > gap_ms:
            gap_count += 1
            if draw_gaps:
                data.append([prev_x + 1, None])
        data.append([x, y])
        prev_x = x

    isolated = []
    last = len(data) - 1
    for i, (x, y) in enumerate(data):
        if y is None:
            continue
        before = i == 0 or data[i - 1][1] is None
        after = i == last or data[i + 1][1] is None
        if before and after:
            isolated.append([x, y])

    return {
        'data': data,
        'isolated': isolated,
        'gap_ms': gap_ms,
        'stats': statistics_of(valid, median_dt, gap_count),
    }


def statistics_of(valid, median_dt=0, gap_count=0):
    """Statistics of a list of real points [(x, y), ...] ordered by x."""
    n = len(valid)
    empty = {
        'n': n, 'min': None, 'minT': None, 'max': None, 'maxT': None,
        'range': None, 'mean': None, 'median': None, 'std': None,
        'first': None, 'firstT': None, 'last': None, 'lastT': None,
        'delta': None, 'interval': None, 'gaps': gap_count,
    }
    if n == 0:
        return empty

    values = [y for _, y in valid]
    lo = min(valid, key=lambda p: p[1])
    hi = max(valid, key=lambda p: p[1])
    mean = math.fsum(values) / n
    std = math.sqrt(math.fsum((v - mean) ** 2 for v in values) / (n - 1)) if n > 1 else None

    empty.update({
        'min': lo[1], 'minT': lo[0],
        'max': hi[1], 'maxT': hi[0],
        'range': hi[1] - lo[1],
        'mean': mean,
        'median': statistics.median(values),
        'std': std,
        'first': valid[0][1], 'firstT': valid[0][0],
        'last': valid[-1][1], 'lastT': valid[-1][0],
        'delta': valid[-1][1] - valid[0][1],
        'interval': median_dt / 1000.0 if median_dt else None,
    })
    return empty
