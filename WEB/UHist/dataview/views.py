import re
import io
import calendar
from django.conf import settings
from django.views.decorators.http import require_POST
from django.contrib.auth.decorators import login_required
from django.shortcuts import render, get_object_or_404
from django.http import HttpResponseBadRequest, HttpResponse, HttpResponseNotFound, Http404,  HttpResponseRedirect, JsonResponse
from django.utils.http import content_disposition_header
from django.utils.translation import gettext as _
from django.utils import timezone
import time
from datetime import datetime, timedelta

from django.db import connection
import json

from .models import TagData
from .analysis import analyse, GAP_FACTOR
from . import postgresql

import csv

# Series colours, in order (tag 1 = black, tag 2 = red, ...).  Must stay readable on white.
COLOR_VALUES = ["#000000", "#ff0000", "#0000ff", "#008000", "#8a2be2", "#e803fc", "#0097a7", "#ff8c00", "#f45b5b", "#ffb700"]
MAX_TAGS = 8
# Optional setting DATAVIEW_GAP_FACTOR: a gap is a pause longer than this many times the usual time between points
GAP_FACTOR = getattr(settings, 'DATAVIEW_GAP_FACTOR', GAP_FACTOR)

# Create your views here.
def dataview(request):

    if not request.user.is_authenticated:
        return render(request, 'registration/logged_out.html')

    context = {
        'title': 'Affichage',
        'DataDateFrom': datetime.now() - timedelta(hours=1),
        'DataDateTo': datetime.now()
    }

    return render(request, 'dataview/dataview.html', context)

def tree_data(request):

    if not request.user.is_authenticated:
        return render(request, 'registration/logged_out.html')

    if connection.vendor == "postgresql":
        return JsonResponse(postgresql.display_list(request.user.username), safe=False)

    with connection.cursor() as cursor:
        cursor.execute("""
                        select cast((Select DataViewID as elementid, Name as text 
                        from Dataview where IsPublic = 1 or OwnerName = %s order by Name for json path) as nvarchar(MAX))

                        """, [request.user.username])
        row = cursor.fetchone()

    return JsonResponse(row[0], safe=False)

def tree_dataselect(request, dataviewid):

    if not request.user.is_authenticated:
        return render(request, 'registration/logged_out.html')

    if connection.vendor == "postgresql":
        return JsonResponse(postgresql.display_list(request.user.username), safe=False)

    with connection.cursor() as cursor:
        cursor.execute("""
                        select cast((Select DataViewID as elementid, Name as text
                        from Dataview where IsPublic = 1 or OwnerName = %s order by Name for json path) as nvarchar(MAX))

                        """, [request.user.username])
        row = cursor.fetchone()

    return JsonResponse(row[0], safe=False)

def get_displayinfo(dataviewid, username):

    with connection.cursor() as cursor:
        cursor.execute("""
                        Select Name, IsPublic, IsReadOnly, OwnerName, IsMultiAxis  
                        from Dataview where DataviewID = %s

                        """, [dataviewid])
        row = cursor.fetchone()

    allowedit = False if username == row[3] else row[2]

    context = {
        'Name': row[0],
        'IsPublic': row[1],
        'IsReadOnly': row[2],
        'OwnerName': row[3],
        'AllowEdit': allowedit,
        'DisplayID': dataviewid,
        'IsMultiAxis': row[4]
    }

    return context

def tree_tagdata(request, id):

    if not request.user.is_authenticated:
        return render(request, 'registration/logged_out.html')

    if connection.vendor == "postgresql":
        return JsonResponse({'taglist': postgresql.tag_tree(id),
                             'selectedtag': get_selectedtags(id),
                             'info': get_displayinfo(id, request.user.username)}, safe=False)

    with connection.cursor() as cursor:
        cursor.execute("""
                        select cast((select (TagGroup.GroupID * -1) as elementid, 
                                TagGroup.Name as text, 
                                'Group' as type,
                                -1 as tagid,
                                0 as 'state.expanded',
                                (select tgt.recordid as elementid,
                                        t.TagID as tagid,
                                        t.TagName as text,
                                        t.Description as description,
                                        'Tag' as type,
                                        case when ( select count(dt.TagID) as checked from DataviewTag dt
                                            where dt.DataviewID = %s and dt.TagID = t.TagID) = 0
                                            then 0
                                            else 1
                                        end as 'state.checked',
                                        case when ( select count(dt.TagID) as checked from DataviewTag dt
                                            where dt.DataviewID = %s and dt.TagID = t.TagID) = 0
                                            then 0
                                            else 1
                                        end as 'state.selected',
                                        0 as 'state.expanded'
                                    from Tags t
                                        join TagGroupTag tgt on tgt.TagID = t.TagID
                                    where tgt.GroupID = TagGroup.GroupID order by t.TagName for json path)  as nodes
                        from TagGroup for json path) as nvarchar(MAX))

                        """, [id,id])
        row = cursor.fetchone()

    data = {
        'taglist': row[0],
        'selectedtag': get_selectedtags(id),
        'info': get_displayinfo(id, request.user.username)
        }

    return JsonResponse( data, safe=False)

def fetch_tagpoints(tagid, dtFrom, dtTo):
    """Points of one tag between two datetimes: [(x_ms, y or None), ...] ordered by time."""

    if connection.vendor == "postgresql":
        rows = postgresql.tag_points(tagid, sql_dt(dtFrom), sql_dt(dtTo))
        return [(int(x), None if y is None else float(y)) for x, y in rows]

    strSQL = """ select CAST(DATEDIFF_BIG(second, '1970-01-01', tdata.[TimeStamp]) AS BIGINT) * 1000,
                        ROUND(tdata.[Value], ISNULL(Tags.DisplayDigits, 2))
                from TagData tdata
                join Tags on Tags.TagID = tdata.TagID
                where tdata.TagID = %s and
                      (tdata.[TimeStamp] between CONVERT(datetime, %s, 126) and CONVERT(datetime, %s, 126))
                order by tdata.[TimeStamp]
            """
    with connection.cursor() as cursor:
        cursor.execute(strSQL, [tagid, sql_dt(dtFrom), sql_dt(dtTo)])
        rows = cursor.fetchall()

    return [(int(x), None if y is None else float(y)) for x, y in rows]


def sql_dt(dt):
    return dt.strftime("%Y-%m-%dT%H:%M:%S") + ".000"


def to_ms(dt):
    """Naive datetime -> ms. The chart shows the wall clock time stored in the database."""
    return calendar.timegm(dt.timetuple()) * 1000


def parse_dt(text, default):
    """'2026-12-16T18:00' or '2026-12-16T18:00:05(.000)' -> datetime.  Browsers drop the seconds when they are 0."""
    if not text:
        return default
    text = text.strip().replace(' ', 'T')[:19]
    for fmt in ("%Y-%m-%dT%H:%M:%S", "%Y-%m-%dT%H:%M"):
        try:
            return datetime.strptime(text, fmt)
        except ValueError:
            pass
    raise ValueError(text)


def get_range(request):
    """(from, to) datetimes from the request. Raises ValueError with a message for the user."""
    now = datetime.now().replace(microsecond=0)
    try:
        dtFrom = parse_dt(request.GET.get('DataDateFrom'), now - timedelta(hours=1))
        dtTo = parse_dt(request.GET.get('DataDateTo'), now)
    except ValueError:
        raise ValueError(_("Date invalide."))
    if dtFrom >= dtTo:
        raise ValueError(_("La date de début doit précéder la date de fin."))
    return dtFrom, dtTo


def get_requested_tags(request, dataviewid):
    """Tag ids from lstTags, else the tags saved in the display. Raises ValueError."""
    lstTags = request.GET.get('lstTags', '').strip()
    if lstTags:
        if not re.fullmatch(r'\d+(,\d+)*', lstTags):
            raise ValueError(_("Liste de tags invalide."))
        tags = [int(t) for t in lstTags.split(',')]
    else:
        tags = [int(t) for t in get_selectedtags(dataviewid)]
    if len(tags) > MAX_TAGS:
        raise ValueError(_("Vous avez atteint le maximum de tags (8)."))
    return tags


def get_taginfo(tagids):
    """{tagid: {name, description, unit, digits, value, timestamp, digitalSet, states}} - snapshot (latest) values."""
    info = {}
    if not tagids:
        return info
    marks = ",".join(["%s"] * len(tagids))
    with connection.cursor() as cursor:
        cursor.execute("""
                        select t.TagID, t.TagName, t.Description, t.EngUnit, t.Value, t.TimeStamp, t.DisplayDigits
                        from vwTagSnapShot_Tags t
                        where t.TagID in (""" + marks + ")", list(tagids))
        rows = cursor.fetchall()
    for tid, name, desc, unit, value, ts, digits in rows:
        info[tid] = {
            'name': name, 'description': desc or '', 'unit': unit or '',
            'digits': digits if digits is not None else 2,
            'value': None if value is None else float(value),
            'timestamp': ts.strftime('%Y-%m-%d %H:%M:%S') if ts else '',
        }
    missing = [t for t in tagids if t not in info]
    if missing:
        marks = ",".join(["%s"] * len(missing))
        with connection.cursor() as cursor:
            cursor.execute("select TagID, TagName, Description, DisplayDigits from Tags where TagID in (" + marks + ")", missing)
            rows = cursor.fetchall()
        for tid, name, desc, digits in rows:
            info[tid] = {'name': name, 'description': desc or '', 'unit': '',
                         'digits': digits if digits is not None else 2, 'value': None, 'timestamp': ''}

    # Tags with a digital set (value -> label): 'states' is {int: label}, None for an ordinary tag.
    # JSON object keys are strings, which is what the page expects (states['1']).
    digital = get_digitalsets(list(info.keys()))
    for tid, inf in info.items():
        ds = digital.get(tid)
        inf['digitalSet'] = ds['name'] if ds else ''
        inf['states'] = ds['states'] if ds else None
        if ds:
            inf['digits'] = 0
    return info


def get_digitalsets(tagids):
    """
    {tagid: {'name': digital set name, 'states': {int value: label}}} for the tags
    that have a digital set (Tags.DigitalSetID = DigitalSet.DigitalSetID -> DigitalSetState).
    Tags without a digital set, or whose set has no states (e.g. the "none" set), are absent.
    """
    result = {}
    if not tagids:
        return result
    marks = ",".join(["%s"] * len(tagids))
    with connection.cursor() as cursor:
        cursor.execute("""
                        select t.TagID, ds.DigitalSetName, s.DigitalSetStateID, s.DigitalSetStateName
                        from Tags t
                            join DigitalSet ds on ds.DigitalSetID = t.DigitalSetID
                            join DigitalSetState s on s.DigitalSetID = ds.DigitalSetID
                        where t.TagID in (""" + marks + ")", list(tagids))
        rows = cursor.fetchall()
    for tid, dsname, value, label in rows:
        entry = result.setdefault(tid, {'name': dsname or '', 'states': {}})
        if value is not None:
            entry['states'][int(value)] = label if label is not None else str(value)
    return result


def get_selectedtags(viewid):
    strSQL = """ 
                select dt.TagID from DataviewTag dt
                where dt.DataviewID = %s order by dt.TagID
            """

    with connection.cursor() as cursor:
        cursor.execute(strSQL, [viewid])
        dataset = cursor.fetchall()

    rows = []

    for row in dataset:
        rows.append(row[0])

    return rows

@login_required
def GetCSV(request):

    try:
        dtFrom, dtTo = get_range(request)
    except ValueError as e:
        return HttpResponseBadRequest(str(e))
    dataDateFrom = sql_dt(dtFrom)
    dataDateTo = sql_dt(dtTo)

    lstTags = request.GET.get('lstTags', '')
    # The tag list is appended to the SQL text: accept only comma-separated integers
    if not re.fullmatch(r'\d+(,\d+)*', lstTags):
        return HttpResponseBadRequest('Invalid tag list')

    # Create the HttpResponse object with the appropriate CSV header.
    response = HttpResponse(content_type='text/csv')
    response['Content-Disposition'] = 'attachment; filename="csv_simple_write.csv"'
    writer = csv.writer(response)

    if connection.vendor == "postgresql":
        header, rows = postgresql.csv_table(dataDateFrom, dataDateTo, [int(t) for t in lstTags.split(',')])
        writer.writerow(header)
    else:
        strSQL = "exec sc_GetTagsCSV %s, %s," + lstTags
        with connection.cursor() as cursor:
            cursor.execute(strSQL, [dataDateFrom, dataDateTo])
            writer.writerow([desc[0] for desc in cursor.description])
            rows = cursor.fetchall()

    for row in rows:
        writer.writerow(list(row))

    return response


@login_required
def export_xlsx(request):
    """Excel export of the tags and period shown on screen (same data as the chart)."""
    try:
        from .excel import build_workbook, ExportTooLarge
        import xlsxwriter  # noqa: F401
    except ImportError:
        return JsonResponse({'error': _("Le module Python XlsxWriter n'est pas installé (pip install XlsxWriter).")}, status=501)

    displayid = request.GET.get('DisplayId', '')
    displayid = int(displayid) if displayid.isdigit() else 0
    try:
        dtFrom, dtTo = get_range(request)
        tagids = get_requested_tags(request, displayid)
    except ValueError as e:
        return JsonResponse({'error': str(e)}, status=400)
    if not tagids:
        return JsonResponse({'error': _("Aucun tag sélectionné.")}, status=400)

    infos = get_taginfo(tagids)
    tags = []
    for i, tid in enumerate(tagids):
        inf = infos.get(tid, {'name': 'Tag %s' % tid, 'description': '', 'unit': '', 'digits': 2,
                              'digitalSet': '', 'states': None})
        tags.append({'name': inf['name'], 'description': inf['description'], 'unit': inf['unit'],
                     'digits': inf['digits'], 'color_hex': COLOR_VALUES[i],
                     'digital_set': inf['digitalSet'],
                     # {int value: label}; None for an ordinary tag
                     'states': {int(k): v for k, v in inf['states'].items()} if inf['states'] else None})

    name, owner = 'Dataview', ''
    if displayid:
        try:
            d = get_displayinfo(displayid, request.user.username)
            name, owner = d['Name'], d['OwnerName']
        except Exception:
            pass
    meta = {'name': name, 'owner': owner, 'dt_from': dtFrom, 'dt_to': dtTo,
            'exported_by': request.user.username, 'exported_at': datetime.now()}

    points = [fetch_tagpoints(tid, dtFrom, dtTo) for tid in tagids]

    buf = io.BytesIO()
    try:
        build_workbook(buf, meta, tags, points)
    except ExportTooLarge:
        return JsonResponse({'error': _("Trop de données pour Excel (plus de 1 000 000 de lignes). Réduisez la période.")}, status=413)

    safe = re.sub(r'[^\w\- ]+', '', name, flags=re.UNICODE).strip().replace(' ', '_') or 'Dataview'
    filename = "uHistorian_%s_%s.xlsx" % (safe, datetime.now().strftime("%Y%m%d_%H%M"))
    response = HttpResponse(buf.getvalue(),
                            content_type='application/vnd.openxmlformats-officedocument.spreadsheetml.sheet')
    response['Content-Disposition'] = content_disposition_header(True, filename)
    return response

@login_required
@require_POST
def CreateDisplay(request):

    strSQL = """ 
                exec sc_CreateDisplay %s
            """

    if connection.vendor == "postgresql":
        row = [postgresql.create_display(request.user.username)]
    else:
        with connection.cursor() as cursor:
            cursor.execute(strSQL, [ request.user.username ])
            row = cursor.fetchone()

    print('new display: ' + str(row[0]))

    # context = {
    #     'displayid': row[0],
    #     }

    return tree_tagdata(request, row[0])

@login_required
@require_POST
def SaveDisplay(request):
    dispalyId = request.POST.get('DisplayId', None)
    print('display id for save: ' + str(dispalyId))
    dispalyName = request.POST.get('txtDisplayName', None)
    print('display name for save: ' + str(dispalyName))
    chkPublic = request.POST.get('chkPublic', 'off')
    print('chkPublic: ' + str(chkPublic))
    chkReadOnly  = request.POST.get('chkReadOnly', 'off')
    print('chkReadOnly: ' + str(chkReadOnly)) 
    chkMultiAxis  = request.POST.get('chkMultiAxis', 'off')
    print('chkMultiAxis: ' + str(chkMultiAxis)) 

    ispublic = True if chkPublic == 'on' else False
    isreadonly = True if chkReadOnly == 'on' else False
    ismultiaxis = True if chkMultiAxis == 'on' else False

    lstTags = request.POST.get('TagList', None)
    if lstTags == None or lstTags == "":
        tags = []
    else:
        tags = lstTags.split(',')

    strSQL = """ 
                update Dataview set Name = %s, IsPublic = %s, IsReadOnly = %s,
                                    UpdatedBy = %s, UpdatedDT=GetDate(),
                                    IsMultiAxis = %s 
                where DataviewID = %s

            """

    with connection.cursor() as cursor:
        cursor.execute(strSQL, [dispalyName, ispublic, isreadonly, request.user.username, ismultiaxis, dispalyId])

    with connection.cursor() as cursor:
        cursor.execute("delete from DataviewTag where DataviewID = %s", [dispalyId])

    strSQL = """ 
                insert into DataviewTag (TagID, DataviewID, UpdatedBy, UpdatedDT) values(%s, %s, %s, GetDate()) 

            """
    for tag in tags:
        with connection.cursor() as cursor:
            cursor.execute(strSQL, [tag, dispalyId, request.user.username])

    context = {
        'success':'OK'
    }

    return JsonResponse(context)

def call_deletedisplay(request, id):

    if not request.user.is_authenticated:
        return render(request, 'registration/logged_out.html')

    print('Call delete Display : ' + str(id))

    with connection.cursor() as cursor:
        cursor.execute("""
                        Select Name, DataviewID
                        from Dataview 
                        where DataviewID = %s
                        
                        """, [id])  
        row = cursor.fetchone()


    context = {
            'DisplayName': row[0],
            'DisplayID': row[1],
            }

    return render(request, 'dataview/dataview_delete.html', context)


@login_required
@require_POST
def DeleteDisplay(request):
    dispalyId = request.POST.get('displayid', None)
    print('display id to delete: ' + str(dispalyId))

    if dispalyId == None:
       context = {
            'title': 'Dataview',
            'result': 'Ok',
            'message': _("L'affichage n'a pas été effacé. Il n'y a pas d'identifiant.")
            } 
    else:
        with connection.cursor() as cursor:
            cursor.execute("delete from Dataview where DataviewID = %s", [dispalyId])

        context = {
                'title': 'Dataview',
                'result': 'Ok',
                'message': _("L'affichage a été effacé.")
                }

    return JsonResponse(context, safe=False)

def GetTagName( TagID ):

    with connection.cursor() as cursor:
        cursor.execute("""
                        select TagName from Tags where TagID = %s

                        """, [TagID])
        row = cursor.fetchone()

    return row[0]

@login_required
def chart_data(request, dataviewid, ):

    multiAxis = request.GET.get('chkMultiAxis', None) is not None
    drawGaps = request.GET.get('chkGaps', None) is not None

    try:
        dtFrom, dtTo = get_range(request)
        tags = get_requested_tags(request, dataviewid)
    except ValueError as e:
        return JsonResponse({'error': str(e)}, status=400)

    infos = get_taginfo(tags)

    series = []
    yaxis = []
    taginfo = []
    stats = []
    for i, tag in enumerate(tags):
        color = COLOR_VALUES[i]
        inf = infos.get(tag, {'name': 'Tag %s' % tag, 'description': '', 'unit': '', 'digits': 2,
                              'value': None, 'timestamp': '', 'digitalSet': '', 'states': None})
        result = analyse(fetch_tagpoints(tag, dtFrom, dtTo), draw_gaps=drawGaps, factor=GAP_FACTOR)

        axis = i if multiAxis else 0
        series.append({
            'name': inf['name'], 'color': color, 'yAxis': axis, 'data': result['data'],
            'custom': {'tagId': tag, 'digits': inf['digits'], 'unit': inf['unit'], 'states': inf['states']},
        })
        if inf['states']:
            # digital set: the value holds until the next point (staircase, no slanted lines)
            series[-1]['step'] = 'left'
        if result['isolated']:
            # a lone point has no line: show it as a marker (linked to its series in the legend)
            series.append({
                'type': 'scatter', 'name': inf['name'], 'color': color, 'yAxis': axis,
                'data': result['isolated'], 'linkedTo': ':previous', 'showInLegend': False,
                'enableMouseTracking': False, 'marker': {'enabled': True, 'radius': 3, 'symbol': 'circle'},
                'custom': {'companion': True},
            })
        if multiAxis:
            yaxis.append({'labels': {'style': {'color': color}},
                          'title': {'text': inf['unit'] or None, 'style': {'color': color}},
                          'lineColor': color, 'lineWidth': 1, 'tickColor': color, 'tickWidth': 1,
                          'opposite': i % 2 == 1, 'gridLineWidth': 1 if i == 0 else 0})

        taginfo.append(dict(inf, id=tag, color=color))
        stats.append(result['stats'])

    if not multiAxis:
        units = {t['unit'] for t in taginfo}
        yaxis.append({'title': {'text': units.pop() if len(units) == 1 and taginfo[0]['unit'] else None},
                      'opposite': False})

    context = {
        'chart': {'series': series, 'yAxis': yaxis},
        'displayid': dataviewid,
        'tags': tags,
        'taginfo': taginfo,
        'stats': stats,
        'range': {'from': to_ms(dtFrom), 'to': to_ms(dtTo),
                  'fromText': dtFrom.strftime('%Y-%m-%d %H:%M:%S'), 'toText': dtTo.strftime('%Y-%m-%d %H:%M:%S')},
        'multiAxis': multiAxis,
    }

    return JsonResponse(context)

def tag_displayvalues(request, id, colorid):

    if not request.user.is_authenticated:
        return render(request, 'registration/logged_out.html')

    print('Display Tag Value Zone: ' + str(id))

    with connection.cursor() as cursor:
        cursor.execute("""
                            select t.TagName, t.Value, t.EngUnit, t.TimeStamp, t.Description, DisplayDigits 
                            from vwTagSnapShot_Tags t
                            where t.TagID = %s 
                        
                        """, [id])  
        row = cursor.fetchone()


    
    if row == None:
        context = {
            'title': 'Valeur actuel du tag',
            'ZoneID': id,
            'TagName': '',
            'TagValue': '',
            'TagUnit': '',
            'TagTimeStamp': '',
            'TagDescription': '',
            'color':''
        }
    else:
        digit = row[5] if row[5] != None else 2
        value = str(f"%.{digit}f" % round(row[1],digit)) if row[1] != None else ''
        context = {
            'title': 'Valeur actuel du tag',
            'ZoneID': id,
            'TagName': row[0],
            'TagValue': value,
            'TagUnit': row[2],
            'TagTimeStamp': row[3],
            'TagDescription': row[4],
            'TagColor': COLOR_VALUES[colorid - 1]
        }

    return render(request, 'dataview/tag_displayvalue.html', context)
