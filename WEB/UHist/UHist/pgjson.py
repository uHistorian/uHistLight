#################################################################################
#
#   uHistorian: rows of a query as SQL Server "for json path" gives them
#
#   Title:  pgjson.py
#   By:     M.Daigle
#   Date:   26DEC2026
#
#   Used by the pages Messages and Events when the database is PostgreSQL.
#
##################################################################################
from datetime import datetime

from django.db import connection


def _value(value):
    if isinstance(value, datetime):
        return value.isoformat(timespec='milliseconds' if value.microsecond else 'seconds')
    return value


def json_rows(sql, keys, params=()):
    """[{key: value}] in the order of the columns of the query; NULL values are omitted."""
    with connection.cursor() as cursor:
        cursor.execute(sql, list(params))
        rows = cursor.fetchall()
    return [{k: _value(v) for k, v in zip(keys, row) if v is not None} for row in rows]
