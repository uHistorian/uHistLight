###########################################################################
#
#  uHistorian PostgreSQL support (Raspberry Pi prototype)
#
#  Title:   DbPg.py
#  By:      M.Daigle
#  Date:    26DEC2026
#
#  PostgreSQL returns unquoted column names in lowercase, while the code reads
#  them as in SQL Server (row.TagID, row.TagName...). install() makes the rows
#  of every pyodbc connection readable by column name in any case, so that
#  the existing code does not change. Loaded by Config.py only when
#  UHIST_DB_ENGINE=postgresql.
#
#  Not covered: cursor.description still returns lowercase names.
###########################################################################


class Row(tuple):
    """A result row: by position like a tuple, or by column name in any case."""

    __slots__ = ()
    _index = {}

    def __getattr__(self, name):
        try:
            return self[self._index[name.lower()]]
        except KeyError:
            raise AttributeError(name) from None


_row_classes = {}


def _row_class(description):
    names = tuple(column[0].lower() for column in description)
    cls = _row_classes.get(names)
    if cls is None:
        index = {name: position for position, name in enumerate(names)}
        cls = _row_classes[names] = type("Row", (Row,), {"__slots__": (), "_index": index})
    return cls


class _Proxy:
    """Forwards to a pyodbc object everything that is not redefined."""

    def __init__(self, target):
        object.__setattr__(self, "_target", target)

    def __getattr__(self, name):
        return getattr(self._target, name)

    def __setattr__(self, name, value):
        setattr(self._target, name, value)

    def __enter__(self):
        self._target.__enter__()
        return self

    def __exit__(self, *exc_info):
        return self._target.__exit__(*exc_info)


class Cursor(_Proxy):

    def execute(self, *args):
        self._target.execute(*args)
        return self

    def fetchone(self):
        row = self._target.fetchone()
        return None if row is None else _row_class(self._target.description)(row)

    def fetchall(self):
        rows = self._target.fetchall()
        if not rows:
            return []
        cls = _row_class(self._target.description)
        return [cls(row) for row in rows]

    def fetchmany(self, *args):
        rows = self._target.fetchmany(*args)
        if not rows:
            return []
        cls = _row_class(self._target.description)
        return [cls(row) for row in rows]

    def __iter__(self):
        return iter(self.fetchone, None)

    def __next__(self):
        row = self.fetchone()
        if row is None:
            raise StopIteration
        return row


class Connection(_Proxy):

    def cursor(self):
        return Cursor(self._target.cursor())

    def execute(self, *args):
        return self.cursor().execute(*args)


def install(pyodbc_module):
    """Make pyodbc_module.connect() return connections with such rows."""
    if getattr(pyodbc_module.connect, "_uhist_pg", False):
        return
    connect = pyodbc_module.connect

    def connect_pg(*args, **kwargs):
        return Connection(connect(*args, **kwargs))

    connect_pg._uhist_pg = True
    pyodbc_module.connect = connect_pg
