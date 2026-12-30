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

from .models import MessageLog
from .forms import MessageLogForm

from tools import tools
from UHist.pgjson import json_rows

# Create your views here.

def GetProgramModeList():
    rs = []
    rs.append(('*', _('<Tous les types>')))
    with connection.cursor() as cursor:
        cursor.execute("""
                        select ProgramName From MessageProgram order by ProgramName
                        """)
        for row in cursor.fetchall():
            rs.append((row[0], row[0]))

    return rs 

def messagelogs(request):

    if not request.user.is_authenticated:
        return render(request, 'registration/logged_out.html')

    messagecodelist = []
    if connection.vendor == "postgresql":
        messagecodelist = json_rows("select MessageCode, Description from MessageType order by MessageCode",
                                    ['MessageCode', 'Description'])
    else:
        with connection.cursor() as cursor:
            cursor.execute(""" 
                            select
                                (select count(*) from MessageType) as cnt, 
                                (SELECT MessageCode, Description
                                FROM   MessageType for json path) as rw
                            """, [])
        
            row = cursor.fetchone()  

        if row[0] > 0:
            messagecodelist = json.loads(row[1])

    context = {
        'title': 'Liste des messages',
        'messagecodelist': messagecodelist,
        'applist': GetProgramModeList(),
        'LogDateFrom': datetime.now() - timedelta(hours=8),
        'LogDateTo': datetime.now()
    }

    return render(request, 'messagelogs/index.html', context)

def grid_data(request):

    if not request.user.is_authenticated:
        return render(request, 'registration/logged_out.html')

    if not request.user.is_authenticated:
        return render(request, 'registration/logged_out.html')

    code = request.GET.get('get[code]', 1)
    application = request.GET.get('get[application]', None)
    logdatefrom = request.GET.get('get[logdatefrom]', (datetime.now() - timedelta(hours=8)).strftime("%Y-%m-%dT%H:%M:%S"))
    logdateto = request.GET.get('get[logdateto]', (timezone.now()).strftime("%Y-%m-%dT%H:%M:%S"))
    description = request.GET.get('get[description]', None)

    logdatefrom = logdatefrom + ".000"
    logdateto = logdateto + ".000"

    print('logdatefrom = ' + logdatefrom)
    print('logdateto = ' + logdateto)
    
    whereclause = ""
    whereclauseparams = []

    if code != None:
        print('code = ' + str(code))
        whereclause = " MessageCode = %s "
        whereclauseparams.append(code)

    if application != None:
        print('application = ' + application)
        if whereclause != "":
            whereclause += " and "
        whereclause += "AppName = %s"
        whereclauseparams.append(application)    

    if whereclause != "":
        whereclause += " and "
    
    whereclause += " (TimeStamp between CONVERT(datetime, %s, 126) and CONVERT(datetime, %s, 126) ) "
    whereclauseparams.append(logdatefrom) 
    whereclauseparams.append(logdateto) 

    if description != None:
        description = '%' + description + '%'
        print('description = ' + description)
        if whereclause != "":
            whereclause += " and "
        whereclause += "MessageLog like %s"
        whereclauseparams.append(description) 

    whereclause = " where " + whereclause

    print("whereclause: " + whereclause)
    print(whereclauseparams)

    if connection.vendor == "postgresql":
        # same filters in PostgreSQL text; as with SQL Server, text filters ignore case
        where = (whereclause.replace("CONVERT(datetime, %s, 126)", "%s::timestamp")
                 .replace("AppName = %s", "lower(AppName) = lower(%s)")
                 .replace("MessageLog like %s", "MessageLog ilike %s"))
        data = json_rows("select MessageID, AppName, TimeStamp, MessageLog from MessageLog" + where,
                         ['MessageID', 'AppName', 'TimeStamp', 'MessageLog'], whereclauseparams)
    else:
        sql = """
                            select cast(
                                    isnull(
                                        (select MessageID, AppName, TimeStamp, MessageLog
                                    from MessageLog
                                    """ + whereclause + """
                                    for json path)
                                
                                    , '[]')
                                 as nvarchar(MAX))
                        
                            """

        print(sql)
        print(whereclauseparams)

        with connection.cursor() as cursor:
            cursor.execute(sql, whereclauseparams)
            row = cursor.fetchone()
        data = json.loads(row[0])

    context = {
        "draw": 0, 
        "recordsTotal": 2, 
        "recordsFiltered": 0, 
        "data": data,
        "result": "ok"
    }

    return JsonResponse(context, safe=False)

class MessageLogContent(UpdateView):
    model = MessageLog
    form_class = MessageLogForm
    template_name = 'messagelogs/messagelog_info.html'

    def get_object(self):
        return get_object_or_404(MessageLog, MessageID=self.kwargs.get("pk"))


    @method_decorator(login_required)
    def dispatch(self, *args, **kwargs):
        self.MessageID = kwargs['pk']
        print('search for message ' + str(self.MessageID))
        return super(MessageLogContent, self).dispatch(*args, **kwargs)

    def form_valid(self, form):
        return HttpResponseRedirect(self.get_success_url())

    def get_success_url(self):
        return reverse('messagelogs') 