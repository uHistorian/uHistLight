from django.test import SimpleTestCase

import io

from .analysis import analyse, state_label


def pts(xs, ys=None):
    return [(x * 1000, (y if ys else x)) for x, y in zip(xs, ys or xs)]


class AnalyseTests(SimpleTestCase):

    def test_gap_breaks_the_line(self):
        # one point every 5 s, then nothing for 60 s
        xs = list(range(0, 50, 5)) + list(range(110, 160, 5))
        r = analyse(pts(xs, [1.0] * len(xs)))
        nones = [i for i, p in enumerate(r['data']) if p[1] is None]
        self.assertEqual(len(nones), 1)
        self.assertEqual(r['stats']['gaps'], 1)
        self.assertEqual(r['data'][nones[0] - 1][0], 45 * 1000)

    def test_gaps_can_be_disabled(self):
        xs = list(range(0, 50, 5)) + list(range(110, 160, 5))
        r = analyse(pts(xs, [1.0] * len(xs)), draw_gaps=False)
        self.assertFalse([p for p in r['data'] if p[1] is None])
        self.assertEqual(r['stats']['gaps'], 1)

    def test_isolated_point(self):
        xs = list(range(0, 50, 5)) + [100] + list(range(150, 200, 5))
        r = analyse(pts(xs, [2.0] * len(xs)))
        self.assertEqual(r['isolated'], [[100000, 2.0]])

    def test_null_value_breaks_the_line_and_is_ignored_in_stats(self):
        r = analyse([(0, 1.0), (5000, None), (10000, 3.0)])
        self.assertEqual(r['stats']['n'], 2)
        self.assertEqual(r['stats']['mean'], 2.0)
        self.assertIn([5000, None], r['data'])

    def test_statistics(self):
        r = analyse([(i * 1000, float(v)) for i, v in enumerate([2, 4, 4, 4, 5, 5, 7, 9])])
        s = r['stats']
        self.assertEqual((s['n'], s['min'], s['max'], s['mean'], s['median']), (8, 2, 9, 5, 4.5))
        self.assertAlmostEqual(s['std'], 2.138089935, places=6)   # sample standard deviation
        self.assertEqual((s['first'], s['last'], s['delta']), (2, 9, 7))

    def test_empty_and_single(self):
        self.assertEqual(analyse([])['stats']['n'], 0)
        one = analyse([(0, 5.0)])
        self.assertIsNone(one['stats']['std'])
        self.assertEqual(one['isolated'], [[0, 5.0]])


class StateLabelTests(SimpleTestCase):

    COLORS = {1: 'Rouge', 2: 'Bleu', 3: 'Noir'}

    def test_label_of_a_value(self):
        self.assertEqual(state_label(self.COLORS, 2.0), 'Bleu')
        self.assertEqual(state_label(self.COLORS, 3), 'Noir')

    def test_no_label(self):
        self.assertIsNone(state_label(self.COLORS, 9))        # value without label
        self.assertIsNone(state_label(self.COLORS, 1.5))      # not a whole number
        self.assertIsNone(state_label(self.COLORS, None))
        self.assertIsNone(state_label(None, 1))               # ordinary tag
        self.assertIsNone(state_label({}, 1))


class ExcelDigitalSetTests(SimpleTestCase):

    def build(self):
        from datetime import datetime
        from .excel import build_workbook
        tags = [
            {'name': 'Couleur', 'description': 'Couleur du produit', 'unit': '', 'digits': 0, 'color_hex': '#000000',
             'digital_set': 'Couleur', 'states': self.COLORS},
            {'name': 'Temp', 'description': '', 'unit': 'C', 'digits': 1, 'color_hex': '#ff0000',
             'digital_set': '', 'states': None},
        ]
        pts = [[(0, 1.0), (5000, 2.0), (10000, 9.0)],
               [(0, 20.5), (5000, 21.0), (10000, 21.5)]]
        meta = {'name': 'Test', 'owner': 'me', 'dt_from': datetime(1970, 1, 1), 'dt_to': datetime(1970, 1, 2),
                'exported_by': 'me', 'exported_at': datetime(2026, 12, 17)}
        buf = io.BytesIO()
        build_workbook(buf, meta, tags, pts)
        buf.seek(0)
        return buf

    COLORS = {1: 'Rouge', 2: 'Bleu', 3: 'Noir'}

    def test_labels_in_workbook(self):
        import openpyxl
        wb = openpyxl.load_workbook(self.build())
        data = wb['Données']
        self.assertEqual([data.cell(r, 2).value for r in (2, 3, 4)], ['Rouge', 'Bleu', 9])   # 9 has no label
        self.assertEqual(data.cell(2, 3).value, 20.5)                                       # ordinary tag stays numeric
        stats = wb['Statistiques']
        self.assertEqual((stats['E2'].value, stats['G2'].value, stats['M2'].value, stats['N2'].value),
                         ('Rouge', 9, 'Rouge', 9))
        self.assertIsNone(stats['J2'].value)                                               # no average for a digital tag
        self.assertEqual(stats['J3'].value, 21.0)
        info = wb['Informations']
        cells = [[c.value for c in row] for row in info.iter_rows()]
        self.assertIn(['Couleur', 2, 'Bleu', None, None, None], [r[:6] for r in cells])
        self.assertEqual(wb['Courbes']['B2'].value, 1.0)                                    # chart data stays numeric
