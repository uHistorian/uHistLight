#################################################################################
#
#   uHistorian PostgreSQL database backend for Django (Raspberry Pi prototype)
#
#   Title:  pgbackend/base.py
#   By:     M.Daigle
#   Date:   26DEC2026
#
#   Django's PostgreSQL backend, with the three behaviours the site has with
#   SQL Server, so that models and views do not change:
#     - names are not case sensitive: db_table 'Tags' is the table tags
#     - boolean fields are stored as 0 / 1 (smallint), as the services expect
#     - "contains", "startswith" and "endswith" searches ignore case
#   Used only when UHIST_DB_ENGINE=postgresql (see settings.py).
#
##################################################################################

from decimal import Context, Decimal

from django.db.backends.postgresql import base, operations
from django.db.models.expressions import Col
from psycopg import postgres
from psycopg.adapt import Dumper


class _BoolAsSmallint(Dumper):
    """True / False are sent to the database as the numbers 1 / 0."""

    oid = postgres.types["int2"].oid

    def dump(self, obj):
        return b"1" if obj else b"0"

    def quote(self, obj):
        return b"'" + self.dump(obj) + b"'::int2"


class DatabaseOperations(operations.DatabaseOperations):

    def quote_name(self, name):
        return super().quote_name(name.lower())

    def conditional_expression_supported_in_where_clause(self, expression):
        # a boolean column is a number here: "column = 1", not "WHERE column"
        if isinstance(expression, Col):
            return False
        return super().conditional_expression_supported_in_where_clause(expression)

    def get_db_converters(self, expression):
        converters = super().get_db_converters(expression)
        internal_type = expression.output_field.get_internal_type()
        if internal_type == "BooleanField":
            converters.append(self._to_bool)
        elif internal_type == "DecimalField":
            converters.append(self._to_decimal)
        return converters

    def _to_bool(self, value, expression, connection):
        return bool(value) if value in (0, 1) else value

    def _to_decimal(self, value, expression, connection):
        # the columns are float: give the field's number of decimals
        if not isinstance(value, float):
            return value
        field = expression.output_field
        number = Context(prec=15).create_decimal_from_float(value)
        return number.quantize(Decimal(1).scaleb(-field.decimal_places))


class DatabaseWrapper(base.DatabaseWrapper):
    ops_class = DatabaseOperations
    operators = {
        **base.DatabaseWrapper.operators,
        "contains": "ILIKE %s",
        "startswith": "ILIKE %s",
        "endswith": "ILIKE %s",
    }

    def get_new_connection(self, conn_params):
        connection = super().get_new_connection(conn_params)
        connection.adapters.register_dumper(bool, _BoolAsSmallint)
        return connection
