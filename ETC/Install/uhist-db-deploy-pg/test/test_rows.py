#!/usr/bin/env python3
# Checks BIN/Lib/DbPg.py without a database: python3 test_rows.py  (26DEC2026)
import os
import sys
import types

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../../BIN/Lib"))
sys.dont_write_bytecode = True
import DbPg


class FakeCursor:
    description = (("tagid",), ("tagname",), ("value",))
    rowcount = 2

    def execute(self, *args):
        self.rows = [(1, "A", 1.5), (2, "B", None)]

    def fetchone(self):
        return self.rows.pop(0) if self.rows else None

    def fetchall(self):
        rows, self.rows = self.rows, []
        return rows


pyodbc = types.SimpleNamespace(connect=lambda *a, **k: types.SimpleNamespace(cursor=FakeCursor))
DbPg.install(pyodbc)
DbPg.install(pyodbc)                      # installing twice changes nothing
cursor = pyodbc.connect("x").cursor()

row = cursor.execute("...").fetchone()
assert (row.TagID, row.tagname, row.VALUE, row[1], len(row)) == (1, "A", 1.5, "A", 3)
tag_id, name, value = row
assert (tag_id, name, value) == (1, "A", 1.5)
assert not hasattr(row, "Missing")
assert [r.TagName for r in cursor.fetchall()] == ["B"]
assert cursor.fetchone() is None and cursor.fetchall() == []
cursor.execute("...")
assert [r.TagID for r in cursor] == [1, 2]
assert cursor.rowcount == 2
print("ALL CHECKS PASSED")
