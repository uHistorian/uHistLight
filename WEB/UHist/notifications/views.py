from django.views.decorators.http import require_POST
from django.shortcuts import render, get_object_or_404
from django.http import HttpResponse, HttpResponseNotFound, Http404,  HttpResponseRedirect, JsonResponse
from django.core.paginator import Paginator
from django.views.decorators.csrf import csrf_protect, csrf_exempt
from django.views.generic.edit import CreateView, UpdateView, DeleteView
from django.urls import reverse_lazy, reverse
from django.contrib.auth.decorators import login_required
from django.utils.decorators import method_decorator
from django.utils.translation import gettext_lazy as _

from django_datatables_view.base_datatable_view import BaseDatatableView
from django.utils.html import escape
from django.utils import timezone

from django.db import connection
import json

from .models import Notification, NotificationCondition
from .forms import NotificationForm, NewNotificationForm, ConditionForm
from . import postgresql

from django.contrib.auth.decorators import user_passes_test
from scadmin.admin import checkAccess

from tools import tools

# ITEMS_PER_PAGE = 6

# Create your views here.
@user_passes_test(checkAccess)
def tree_data(request):

    if not request.user.is_authenticated:
        return render(request, 'registration/logged_out.html')

    if connection.vendor == 'postgresql':
        return JsonResponse(postgresql.tree(), safe=False)

    with connection.cursor() as cursor:
        cursor.execute("""
                        select cast((select isnull(Notification.NotificationID, 0) as elementid, case when Notification.Active = 1 then 'icon notif_green' else 'icon notification' end as icon, isnull(Notification.NotificationID, 0) as notificationid, 'Notification' as type, 
                        Notification.NotificationName + '<div class=''pull-right btn-group btn-group-sm''>
                                                            <button class=''btn btn-default'' onclick=''AddCondition(' + cast(Notification.NotificationID as varchar(6)) + ')''>
                                                                <i class=''glyphicon glyphicon-plus''></i>
                                                            </button>
                                                        </div>' as text, 
                                (select isnull(NotificationCondition.RecordID, 0) as elementid, isnull(NotificationCondition.ConditionID, 0) as conditionid, isnull(NotificationCondition.NotificationID, 0) as notificationid, 'icon condition' as icon, 'Condition' as type, NotificationCondition.ConditionName as text 
                            from NotificationCondition where NotificationCondition.NotificationID = Notification.NotificationID for json path) as nodes 
                        from Notification for json path) as nvarchar(MAX))
                        
                        """)
        row = cursor.fetchone()

    return JsonResponse(row[0], safe=False)

@user_passes_test(checkAccess)
def notifications(request):

    if not request.user.is_authenticated:
        return render(request, 'registration/logged_out.html')

    sType = request.GET.get('type', None)
    notificationid = request.GET.get('get[notification]', None)
    conditionid = request.GET.get('get[condition]', None)

    print('type = ' + str(sType))
    print('notificationid = ' + str(notificationid))
    print('conditionid = ' + str(conditionid))

    context = {
        'title': _('Liste des notifications'),
        'NotificationID': notificationid,
        'ConditionID': conditionid,
        'Type': sType,
    }

    return render(request, 'notifications/index.html', context)

class NotificationUpdateContent(UpdateView):
    model = Notification
    form_class = NotificationForm
    template_name = 'notifications/notification_info.html'

    def get_object(self):
        return get_object_or_404(Notification, NotificationID=self.kwargs.get("pk"))


    @method_decorator(login_required)
    def dispatch(self, *args, **kwargs):
        self.NotificationID = kwargs['pk']
        print('search for notification ' + str(self.NotificationID))
        return super(NotificationUpdateContent, self).dispatch(*args, **kwargs)

    def form_valid(self, form):
        obj = form.save(commit=False)
        obj.UpdatedBy = self.request.user.username
        obj.UpdatedDT = timezone.now()
        obj.save()   
        print('Notification saved successfully...')
        return HttpResponseRedirect(self.get_success_url() + '?&type=Notification&get[notification]=' + str(obj.NotificationID))

    def get_success_url(self):
        return reverse('notifications')    

class NotificationCreate(CreateView):
    model = Notification
    form_class = NewNotificationForm
    template_name = 'notifications/notification_info.html'

    @method_decorator(login_required)
    def dispatch(self, *args, **kwargs):
        return super(NotificationCreate, self).dispatch(*args, **kwargs)

    def form_valid(self, form):
        print("Create Notification....Saving") 
        obj = form.save(commit=False)
        obj.UpdatedBy = self.request.user.username
        obj.UpdatedDT = timezone.now()
        print("Create Notification....Saved")
        obj.save()
        print("create done: " + str(obj.NotificationID))
        return HttpResponseRedirect(self.get_success_url() + '?&type=Notification&get[notification]=' + str(obj.NotificationID))
 
    def get_success_url(self):
        return reverse('notifications')   

class NotificationDelete(DeleteView):
    model = Notification
    template_name = 'notifications/obj_check_delete.html'
    success_url = '/notifications'

    @method_decorator(login_required)
    def dispatch(self, *args, **kwargs):
        return super(NotificationDelete, self).dispatch(*args, **kwargs)        

class ConditionUpdateContent(UpdateView):
    model = NotificationCondition
    form_class = ConditionForm
    template_name = 'notifications/condition_info.html'

    def get_object(self):
        return get_object_or_404(NotificationCondition, RecordID=self.kwargs.get("pk"))


    @method_decorator(login_required)
    def dispatch(self, *args, **kwargs):
        self.RecordID = kwargs['pk']
        print('search for condition ' + str(self.RecordID))
        return super(ConditionUpdateContent, self).dispatch(*args, **kwargs)

    def form_valid(self, form):
        obj = form.save(commit=False)
        obj.UpdatedBy = self.request.user.username
        obj.UpdatedDT = timezone.now()
        obj.save()   
        return HttpResponseRedirect(self.get_success_url() + '?&type=Condition&get[notification]=' + str(obj.NotificationID) + '&get[condition]=' + str(obj.RecordID))

    def get_success_url(self):
        return reverse('notifications')   

@require_POST
def add_condition(request, id):

    if not request.user.is_authenticated:
        return render(request, 'registration/logged_out.html')

    strSQL = "exec sc_AddNotificationCondition %s"
    if connection.vendor == 'postgresql':
        strSQL = "select sc_addnotificationcondition(%s)"

    with connection.cursor() as cursor:
        cursor.execute(strSQL, [id])
        row = cursor.fetchone()
    
    context = {
                'NotificationID': id,
                'RecordID': row[0]
                }
        
    return JsonResponse(context, safe=False)        


class ConditionDelete(DeleteView):
    model = NotificationCondition
    template_name = 'notifications/condition_delete.html'
    success_url = '/notifications'

    @method_decorator(login_required)
    def dispatch(self, *args, **kwargs):
        self.RecordID = kwargs['pk']
        return super(ConditionDelete, self).dispatch(*args, **kwargs)    

@user_passes_test(checkAccess)
def contact_table(request, id):

    if not request.user.is_authenticated:
        return render(request, 'registration/logged_out.html')

    if connection.vendor == 'postgresql':
        contactlist = postgresql.contacts()
        contacts = postgresql.notification_contacts(id)
    else:
        contactlist = []
        with connection.cursor() as cursor:
            cursor.execute(""" 
                            select
                                (select count(*) from Contact) as cnt, 
                                (SELECT Contact.ContactID, Contact.ContactName
                                FROM   Contact for json path) as rw
                            """, [])
        
            row = cursor.fetchone()  

        if row[0] > 0:
            contactlist = json.loads(row[1])


        contacts = []
        with connection.cursor() as cursor:
            cursor.execute(""" 
                            select
                                (select count(*) from NotificationContact where NotificationContact.NotificationID = %s) as cnt, 
                                (SELECT NotificationContact.NotificationID, Contact.ContactID, Contact.ContactName, Contact.ContactEmail, Contact.ContactSMS
                                FROM   NotificationContact INNER JOIN
                                    Contact ON NotificationContact.ContactID = Contact.ContactID
                                where NotificationContact.NotificationID = %s
                                for json path) as rw
                            """, [id, id])
        
            row = cursor.fetchone()  

        if row[0] > 0:
            contacts = json.loads(row[1])

    context = {
        'title': _('Liste des contacts'),
        'NotificationID': id,
        'contacts': contacts,
        'contactlist':contactlist
    }

    return render(request, 'notifications/contact_table.html', context)

@user_passes_test(checkAccess)
@require_POST
def remove_contact(request, notifid, contactid):

    if not request.user.is_authenticated:
        return render(request, 'registration/logged_out.html')

    print('remove ' + str(notifid) + ' ' + str(contactid))
    with connection.cursor() as cursor:
        cursor.execute(""" 
                        delete from notificationcontact where notificationid = %s and contactid = %s

                        """, [notifid, contactid])
        
    context = {
            'success': 'Ok'
            }

    return JsonResponse(context, safe=False)   

@user_passes_test(checkAccess)
@require_POST
def add_contact(request, notifid, contactid):

    if not request.user.is_authenticated:
        return render(request, 'registration/logged_out.html')

    print('add ' + str(notifid) + ' ' + str(contactid))
    with connection.cursor() as cursor:
        strSQL = """ 
                        exec sc_addnotificationcontact %s, %s
                        """
        if connection.vendor == 'postgresql':
            strSQL = "select sc_addnotificationcontact(%s, %s)"
        cursor.execute(strSQL, [notifid, contactid])
        row = cursor.fetchone()

    context = {
            'success': 'Ok',
            'rowcount': row[0]
            }

    return JsonResponse(context, safe=False)   