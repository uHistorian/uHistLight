from django.shortcuts import render, get_object_or_404
from django.http import HttpResponse, HttpResponseNotFound, Http404,  HttpResponseRedirect, JsonResponse
from django.core.paginator import Paginator
from django.views.decorators.csrf import csrf_protect, csrf_exempt
from django.views.generic.edit import CreateView, UpdateView, DeleteView
from django.urls import reverse_lazy, reverse
from django.contrib.auth.decorators import login_required
from django.utils.decorators import method_decorator
from django.utils.translation import gettext as _

from django_datatables_view.base_datatable_view import BaseDatatableView
from django.utils.html import escape
from django.utils import timezone
from datetime import datetime, timedelta

from django.db import connection
import json

from .models import vwEventViewer,EventViewerPopupModel
from .forms import EventViewerForm,EventViewerPopupForm

from tools import tools
from UHist.pgjson import json_rows

# Create your views here.

def eventviewer(request):

    if not request.user.is_authenticated:
        return render(request, 'registration/logged_out.html')

    eventtypelist = []
    if connection.vendor == "postgresql":
        eventtypelist = json_rows("select EventCode, EventType from EventType order by EventCode",
                                  ['EventCode', 'EventType'])
    else:
        sql = """ 
                            select
                                (select count(*) from EventType) as cnt, 
                                (SELECT EventCode,EventType  
                                FROM   EventType for json path) as rw
                            """
        print(sql)                        
        with connection.cursor() as cursor:
            cursor.execute(sql)
            row = cursor.fetchone()  
        
        print('row: ' + str(row[0]))

        if row[0] > 0:
            eventtypelist = json.loads(row[1])
        
        print(eventtypelist)

    context = {
        'title': 'Liste des evenements',
        'eventtypelist': eventtypelist,
        'EventDateFrom': datetime.now() - timedelta(hours=24),
        'EventDateTo': datetime.now()
    }

    return render(request, 'eventviewer/index.html', context)

def grid_rows_postgresql(whereclause, params):
    # same columns and defaults as the SQL Server query of grid_dataEV
    where = whereclause.replace("CONVERT(datetime, %s, 126)", "%s::timestamp")
    keys = ['EventID', 'EventType', 'Status', 'TimeStamp', 'StartTime', 'EndTime', 'DurationStr',
            'ConditionString', 'NotificationID', 'OtherID', 'Active']
    return json_rows("""select EventID, EventType, Status, TimeStamp,
                               coalesce(StartTime, timestamp '1900-01-01'),
                               coalesce(EndTime, timestamp '1900-01-01'),
                               coalesce(DurationStr, ' '), coalesce(ConditionString, ' '),
                               coalesce(NotificationID, 0), coalesce(OtherID, 0),
                               case Active when 1 then 1 else 0 end
                        from vwEventViewer""" + where, keys, params)

def grid_dataEV(request):

    if not request.user.is_authenticated:
        return render(request, 'registration/logged_out.html')

    if not request.user.is_authenticated:
        return render(request, 'registration/logged_out.html')

    code = request.GET.get('get[code]',1)
    eventdatefrom = request.GET.get('get[eventdatefrom]', (datetime.now() - timedelta(hours=24)).strftime("%Y-%m-%dT%H:%M:%S"))
    eventdateto = request.GET.get('get[eventdateto]', (timezone.now()).strftime("%Y-%m-%dT%H:%M:%S"))
    # description = request.GET.get('get[description]', None)

    eventdatefrom = eventdatefrom + ".000"
    eventdateto = eventdateto + ".000"
    
    # print('')
    # print('')
    # print('!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!')
    
    # print('eventdatefrom = ' + eventdatefrom)
    # print('eventdateto = ' + eventdateto)
    
    whereclause = ""
    whereclauseparams = []

    if code != None and code != '0':
        print('code = ' + str(code))
        whereclause = " EventCode = %s "
        whereclauseparams.append(code)
    else:
        print('NO CODE FILTERING')

    # if etype != None:
        # print('etype = ' + str(etype))
        # if whereclause != "":
            # whereclause += " and "
        # whereclause += "EventCode = %s"
        # whereclauseparams.append(etype)    

    if whereclause != "":
        whereclause += " and "
    
    whereclause += " (TimeStamp between CONVERT(datetime, %s, 126) and CONVERT(datetime, %s, 126) ) "
    whereclauseparams.append(eventdatefrom) 
    whereclauseparams.append(eventdateto) 

    whereclause = " where " + whereclause

    # print("whereclause: " + whereclause)
    # print(whereclauseparams)

    if connection.vendor == "postgresql":
        data = grid_rows_postgresql(whereclause, whereclauseparams)
    else:
        sql = """
                            select cast(
                                    isnull(
                                        (select EventID, EventType, Status, TimeStamp, 
                                        ISNULL(StartTime,0) AS StartTime,
                                        ISNULL(EndTime,0) AS EndTime,
                                        ISNULL(DurationStr,' ') AS DurationStr, 
                                        ISNULL(ConditionString,' ') AS ConditionString,
                                        ISNULL(NotificationID,0) AS NotificationID,
                                        ISNULL(OtherID,0) AS OtherID,
                                        CASE Active WHEN 'True' THEN 1 ELSE 0 END AS Active 
                                    from vwEventViewer 
                                    """ + whereclause + """
                                    for json path)
                                
                                    , '[]')
                                 as nvarchar(MAX))
                        
                            """

        # print(sql)
        # print(whereclauseparams)

        with connection.cursor() as cursor:
            cursor.execute(sql, whereclauseparams)
            row = cursor.fetchone()
        # print(row[0])
        data = json.loads(row[0])

    # Both queries return 1/0: label it in the user's language
    active, inactive = _("Actif"), _("Inactif")
    for event in data:
        event['Active'] = active if event['Active'] == 1 else inactive

    context = {
        "draw": 0, 
        "recordsTotal": 2, 
        "recordsFiltered": 0, 
        "data": data,
        "result": "ok"
    }

    return JsonResponse(context, safe=False)

class EventViewerToSave(UpdateView):
    model = EventViewerPopupModel
    form_class = EventViewerPopupForm
    template_name = 'eventviewer/eventviewer_info.html'

    def get_object(self):
        return get_object_or_404(EventViewerPopupModel, EventID=self.kwargs.get("pk"))

    @method_decorator(login_required)
    def dispatch(self, *args, **kwargs):
        self.EventID = kwargs['pk']
        print('search for event ' + str(self.EventID))
        return super(EventViewerToSave, self).dispatch(*args, **kwargs)

    def form_valid(self, form):
        print('success !!!!')
        obj = form.save(commit=False)
        obj.UpdatedBy = self.request.user.username
        obj.UpdatedDT = timezone.now()
        obj.save()           
        # return super(EventViewerToSave, self).form_valid(form)
        return HttpResponseRedirect(self.get_success_url())

    def get_success_url(self):
        return reverse('eventviewer') 
        

        
