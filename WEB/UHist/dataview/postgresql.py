#################################################################################
#
#   uHistorian trend page: the queries that differ on PostgreSQL
#
#   Title:  dataview/postgresql.py
#   By:     M.Daigle
#   Date:   26DEC2026
#
#   Same results as the SQL Server text of views.py and as the procedures
#   sc_CreateDisplay and sc_GetTagsCSV. Used only when the database is PostgreSQL.
#
##################################################################################
import json

from django.db import connection


def _rows(sql, params=()):
    with connection.cursor() as cursor:
        cursor.execute(sql, list(params))
        return cursor.fetchall()


def _json(items):
    # like "for json path": a text, and nothing (null) when there is no row
    return json.dumps(items) if items else None


def display_list(username):
    rows = _rows("""select DataViewID, Name from Dataview
                    where IsPublic = 1 or OwnerName = %s order by Name""", [username])
    return _json([{'elementid': i, 'text': name} for i, name in rows])


def tag_tree(dataviewid):
    """Tag groups and their tags; the tags of the display are checked."""
    selected = {r[0] for r in _rows("select TagID from DataviewTag where DataviewID = %s", [dataviewid])}
    nodes = {}
    for groupid, recordid, tagid, tagname, description in _rows(
            """select tgt.GroupID, tgt.RecordID, t.TagID, t.TagName, t.Description
               from Tags t join TagGroupTag tgt on tgt.TagID = t.TagID
               order by t.TagName"""):
        checked = 1 if tagid in selected else 0
        node = {'elementid': recordid, 'tagid': tagid, 'text': tagname, 'type': 'Tag',
                'state': {'checked': checked, 'selected': checked, 'expanded': 0}}
        if description is not None:
            node['description'] = description
        nodes.setdefault(groupid, []).append(node)

    groups = []
    for groupid, name in _rows("select GroupID, Name from TagGroup order by GroupID"):
        group = {'elementid': -groupid, 'text': name, 'type': 'Group', 'tagid': -1,
                 'state': {'expanded': 0}}
        if groupid in nodes:
            group['nodes'] = nodes[groupid]
        groups.append(group)
    return _json(groups)


def tag_points(tagid, date_from, date_to):
    """[(x_ms, y or None), ...]: the time stored in the database, without time zone."""
    return _rows("""select floor(extract(epoch from d.timestamp))::bigint * 1000,
                           round(d.value::numeric, coalesce(t.DisplayDigits, 2))
                    from TagData d join Tags t on t.TagID = d.TagID
                    where d.TagID = %s and d.timestamp between %s::timestamp and %s::timestamp
                    order by d.timestamp""", [tagid, date_from, date_to])


def create_display(username):
    dataviewid = _rows("""insert into Dataview (Name, IsPublic, IsReadOnly, OwnerName, CreatedDT, UpdatedBy)
                          values ('Nouveau', 1, 0, %s, getdate(), %s) returning DataViewID""",
                       [username, username])[0][0]
    with connection.cursor() as cursor:
        cursor.execute("update Dataview set Name = Name || ' ' || DataViewID where DataViewID = %s",
                       [dataviewid])
    return dataviewid


def csv_table(date_from, date_to, tagids):
    """Header and rows of the CSV: one line per time, one column per tag."""
    marks = ",".join(["%s"] * len(tagids))
    tags = _rows("select TagID, TagName, DisplayDigits from Tags where TagID in (" + marks + ") order by TagID",
                 tagids)
    column = {tag[0]: i for i, tag in enumerate(tags)}
    values = _rows("""select to_char(d.timestamp, 'YYYY-MM-DD HH24:MI:SS'), d.TagID,
                             round(sum(d.value)::numeric, coalesce(t.DisplayDigits, 2))
                      from TagData d join Tags t on t.TagID = d.TagID
                      where d.timestamp between %s::timestamp and %s::timestamp and d.TagID in (""" + marks + """)
                      group by d.timestamp, d.TagID, t.DisplayDigits
                      order by d.timestamp""", [date_from, date_to] + list(tagids))
    rows, last = [], None
    for timestamp, tagid, value in values:
        if timestamp != last:
            rows.append([timestamp] + [''] * len(tags))
            last = timestamp
        rows[-1][column[tagid] + 1] = '%.15g' % float(value)
    return ['Timestamp'] + [tag[1] for tag in tags], rows
