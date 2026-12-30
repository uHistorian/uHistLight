"""
Excel (.xlsx) export for Dataview, built with XlsxWriter (pip install XlsxWriter).

Sheets:
  Données        one row per timestamp, one column per tag (real dates and numbers)
  Statistiques   one row per tag
  Graphique      native Excel chart (only when the data is small enough)
  Informations   display, period, tags, export details
  Courbes        data used by the chart (a blank row marks a data gap)

Tags that have a digital set (value -> label, e.g. 1=Rouge) show the label in
Données and Statistiques; Informations lists every value with its label, and
Courbes keeps the numbers because the chart needs them.

Modified: 17DEC2026
"""
from django.utils.translation import gettext as _

from .analysis import analyse, state_label

EXCEL_MAX_ROWS = 1000000      # Excel limit is 1 048 576 rows
CHART_MAX_ROWS = 200000       # above this the chart sheet is skipped

DATE_FMT = 'yyyy-mm-dd hh:mm:ss'


class ExportTooLarge(Exception):
    pass


def to_serial(x_ms):
    """Milliseconds since 1970 -> Excel date serial number."""
    return x_ms / 86400000.0 + 25569.0


def num_format(digits):
    return '0.' + '0' * digits if digits > 0 else '0'


def header_text(tag):
    return '%s (%s)' % (tag['name'], tag['unit']) if tag.get('unit') else tag['name']


def build_workbook(output, meta, tags, points_by_tag):
    """
    Write the workbook to `output` (a file-like object).

    meta           dict: name, owner, dt_from, dt_to, exported_by, exported_at
    tags           list of dict: name, description, unit, digits, color_hex,
                   digital_set (name or ''), states ({int: label} or None)
    points_by_tag  list of [(x_ms, y|None), ...] in the same order as `tags`

    Returns the number of data rows.  Raises ExportTooLarge.
    """
    import xlsxwriter

    S_DATA, S_STATS, S_CHART, S_INFO, S_CURVES = _('Données'), _('Statistiques'), _('Graphique'), _('Informations'), _('Courbes')

    maps = [{x: y for x, y in pts if y is not None} for pts in points_by_tag]
    all_x = sorted(set().union(*[m.keys() for m in maps])) if maps else []
    if len(all_x) > EXCEL_MAX_ROWS:
        raise ExportTooLarge(len(all_x))

    analysed = [analyse(pts, draw_gaps=True) for pts in points_by_tag]

    wb = xlsxwriter.Workbook(output, {'constant_memory': True})
    wb.set_properties({'title': meta['name'], 'author': meta['exported_by'],
                       'comments': 'uHistorian Dataview'})

    head = wb.add_format({'bold': True, 'font_color': '#FFFFFF', 'bg_color': '#333333',
                          'align': 'center', 'valign': 'vcenter', 'text_wrap': True, 'border': 1})
    date_f = wb.add_format({'num_format': DATE_FMT, 'align': 'left'})
    bold = wb.add_format({'bold': True})
    title_f = wb.add_format({'bold': True, 'font_size': 14})
    text_f = wb.add_format({'align': 'left'})
    num_formats = [wb.add_format({'num_format': num_format(t['digits'])}) for t in tags]
    std_formats = [wb.add_format({'num_format': num_format(min(t['digits'] + 1, 6))}) for t in tags]
    int_f = wb.add_format({'num_format': '#,##0'})
    sec_f = wb.add_format({'num_format': '0.###'})

    # ---- Données
    ws = wb.add_worksheet(S_DATA)
    ws.set_row(0, 32)
    ws.write_string(0, 0, _('Horodatage'), head)
    ws.set_column(0, 0, 21)
    for i, t in enumerate(tags):
        text = header_text(t)
        ws.write_string(0, i + 1, text, head)
        ws.set_column(i + 1, i + 1, min(max(14, len(text) + 2), 40))
    for r, x in enumerate(all_x, start=1):
        ws.write_number(r, 0, to_serial(x), date_f)
        for i, m in enumerate(maps):
            y = m.get(x)
            if y is not None:
                label = state_label(tags[i].get('states'), y)
                if label is not None:
                    ws.write_string(r, i + 1, label, text_f)
                else:
                    ws.write_number(r, i + 1, y, num_formats[i])
    ws.freeze_panes(1, 1)
    ws.autofilter(0, 0, max(len(all_x), 1), len(tags))

    # ---- Statistiques
    ws = wb.add_worksheet(S_STATS)
    cols = [_('Tag'), _('Description'), _('Unité'), _('Points'), _('Min'), _('Date du min'), _('Max'), _('Date du max'),
            _('Étendue'), _('Moyenne'), _('Médiane'), _('Écart-type'), _('Premier'), _('Dernier'), _('Variation'),
            _('Intervalle médian (s)'), _('Trous')]
    ws.set_row(0, 32)
    for c, label in enumerate(cols):
        ws.write_string(0, c, label, head)
    widths = [34, 30, 8, 10, 11, 20, 11, 20, 11, 11, 11, 11, 11, 11, 11, 12, 8]
    for c, w in enumerate(widths):
        ws.set_column(c, c, w)
    for r, (t, a) in enumerate(zip(tags, analysed), start=1):
        s = a['stats']
        nf, sf = num_formats[r - 1], std_formats[r - 1]
        ws.write_string(r, 0, t['name'], text_f)
        ws.write_string(r, 1, t['description'] or '', text_f)
        ws.write_string(r, 2, t['unit'] or '', text_f)
        ws.write_number(r, 3, s['n'], int_f)
        states = t.get('states')
        for c, key, fmt in ((4, 'min', nf), (6, 'max', nf), (8, 'range', nf), (9, 'mean', nf),
                            (10, 'median', nf), (11, 'std', sf), (12, 'first', nf),
                            (13, 'last', nf), (14, 'delta', nf)):
            if s[key] is None:
                continue
            if states:
                # digital set: only min, max, first and last mean something, and they are shown as labels
                if key in ('min', 'max', 'first', 'last'):
                    label = state_label(states, s[key])
                    if label is not None:
                        ws.write_string(r, c, label, text_f)
                    else:
                        ws.write_number(r, c, s[key], nf)
                continue
            ws.write_number(r, c, s[key], fmt)
        for c, key in ((5, 'minT'), (7, 'maxT')):
            if s[key] is not None:
                ws.write_number(r, c, to_serial(s[key]), date_f)
        if s['interval'] is not None:
            ws.write_number(r, 15, s['interval'], sec_f)
        ws.write_number(r, 16, s['gaps'], int_f)
    ws.freeze_panes(1, 1)

    # ---- Graphique + Courbes (decided now, created in the right tab order)
    max_len = max([len(a['data']) for a in analysed] + [0])
    with_chart = bool(tags) and 0 < max_len <= CHART_MAX_ROWS
    chartsheet = wb.add_chartsheet(S_CHART) if with_chart else None

    # ---- Informations
    ws = wb.add_worksheet(S_INFO)
    ws.set_column(0, 0, 26)
    ws.set_column(1, 1, 36)
    ws.set_column(2, 5, 22)
    ws.write_string(0, 0, 'uHistorian - Dataview', title_f)
    info = [
        (_('Affichage'), meta['name']),
        (_('Créateur'), meta['owner'] or ''),
        (_('Début de la période'), meta['dt_from'].strftime('%Y-%m-%d %H:%M:%S')),
        (_('Fin de la période'), meta['dt_to'].strftime('%Y-%m-%d %H:%M:%S')),
        (_('Exporté le'), meta['exported_at'].strftime('%Y-%m-%d %H:%M:%S')),
        (_('Exporté par'), meta['exported_by']),
        (_('Nombre de lignes'), len(all_x)),
    ]
    row = 2
    for label, value in info:
        ws.write_string(row, 0, label, bold)
        if isinstance(value, int):
            ws.write_number(row, 1, value, wb.add_format({'align': 'left', 'num_format': '#,##0'}))
        else:
            ws.write_string(row, 1, str(value), text_f)
        row += 1
    if not with_chart and tags:
        ws.write_string(row, 0, _('Graphique'), bold)
        ws.write_string(row, 1, _('Non inclus (trop de points). Réduisez la période.'), text_f)
        row += 1
    row += 1
    for c, label in enumerate([_('Tag'), _('Description'), _('Unité'), _('Décimales'), _('Couleur dans Dataview'),
                               _('Ensemble numérique')]):
        ws.write_string(row, c, label, head)
    row += 1
    for t in tags:
        ws.write_string(row, 0, t['name'], text_f)
        ws.write_string(row, 1, t['description'] or '', text_f)
        ws.write_string(row, 2, t['unit'] or '', text_f)
        ws.write_number(row, 3, t['digits'], text_f)
        ws.write_string(row, 4, '', wb.add_format({'bg_color': t['color_hex'], 'border': 1}))
        ws.write_string(row, 5, t.get('digital_set') or '', text_f)
        row += 1

    # Legend of the digital sets: the number stored in the database and its label
    digital_tags = [t for t in tags if t.get('states')]
    if digital_tags:
        row += 1
        for c, label in enumerate([_('Tag'), _('Valeur'), _('Étiquette')]):
            ws.write_string(row, c, label, head)
        row += 1
        for t in digital_tags:
            for value, label in sorted(t['states'].items()):
                ws.write_string(row, 0, t['name'], text_f)
                ws.write_number(row, 1, value, text_f)
                ws.write_string(row, 2, label, text_f)
                row += 1

    # ---- Courbes
    if with_chart:
        ws = wb.add_worksheet(S_CURVES)
        for i, t in enumerate(tags):
            ws.write_string(0, 2 * i, header_text(t) + ' - ' + _('horodatage'), head)
            ws.write_string(0, 2 * i + 1, header_text(t), head)
            ws.set_column(2 * i, 2 * i, 20)
            ws.set_column(2 * i + 1, 2 * i + 1, 16)
        for r in range(max_len):
            for i, a in enumerate(analysed):
                if r < len(a['data']):
                    x, y = a['data'][r]
                    if y is not None:  # None = gap: leave the cells empty
                        ws.write_number(r + 1, 2 * i, to_serial(x), date_f)
                        ws.write_number(r + 1, 2 * i + 1, y, num_formats[i])

        chart = wb.add_chart({'type': 'scatter', 'subtype': 'straight'})
        for i, t in enumerate(tags):
            n = len(analysed[i]['data'])
            chart.add_series({
                'name': [S_CURVES, 0, 2 * i + 1],
                'categories': [S_CURVES, 1, 2 * i, n, 2 * i],
                'values': [S_CURVES, 1, 2 * i + 1, n, 2 * i + 1],
                'line': {'color': t['color_hex'], 'width': 1.25},
                'marker': {'type': 'none'},
            })
        chart.show_blanks_as('gap')
        chart.set_title({'name': meta['name'], 'name_font': {'size': 13}})
        chart.set_x_axis({
            'num_format': 'yyyy-mm-dd hh:mm', 'min': to_serial(_ms(meta['dt_from'])),
            'max': to_serial(_ms(meta['dt_to'])), 'label_position': 'low',
            'major_gridlines': {'visible': True, 'line': {'color': '#E0E0E0'}},
            'num_font': {'rotation': -45},
        })
        chart.set_y_axis({'major_gridlines': {'visible': True, 'line': {'color': '#E0E0E0'}}})
        chart.set_legend({'position': 'bottom'})
        chartsheet.set_chart(chart)

    wb.close()
    return len(all_x)


def _ms(dt):
    """Naive datetime (local wall clock) -> ms, same convention as the chart."""
    import calendar
    return calendar.timegm(dt.timetuple()) * 1000
