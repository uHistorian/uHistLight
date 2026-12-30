from django.views.decorators.http import require_POST
from django.contrib.auth.mixins import LoginRequiredMixin
from django.shortcuts import render, get_object_or_404
from django.http import HttpResponse, HttpResponseNotFound, Http404,  HttpResponseRedirect, JsonResponse

from django.core.paginator import Paginator
from django.views.decorators.csrf import csrf_protect
from django.views.decorators.csrf import csrf_exempt
from django.views.generic.edit import CreateView, UpdateView, DeleteView
from django.urls import reverse_lazy, reverse
from django.contrib.auth.decorators import login_required
from django.utils.decorators import method_decorator
from django.utils.translation import gettext_lazy as _

from django_datatables_view.base_datatable_view import BaseDatatableView
from django.utils.html import escape
from django.utils import timezone

from UHist.pgjson import json_rows
from .models import TagGroup, TagGroupTag, Tags
from .forms import TagGroupForm

from django.db import connection
import json

from django.contrib.auth.decorators import user_passes_test
from scadmin.admin import checkAccess

from tools import tools

# "All Tags" group, also protected by SQL triggers
DEFAULT_GROUP_ID = 1

# Create your views here.
@user_passes_test(checkAccess)
def index(request):

    if not request.user.is_authenticated:
        return render(request, 'registration/logged_out.html')

    group_list = TagGroup.objects.all().order_by('GroupID')
    
   
    context = {
        'title': _('List of Tags'),
        'group_list': group_list
    }

    return render(request, 'taggroups/index.html', context)

@user_passes_test(checkAccess)
def tree_data(request):

    if not request.user.is_authenticated:
        return render(request, 'registration/logged_out.html')

    if connection.vendor == "postgresql":
        rows = json_rows("select coalesce(GroupID, 0), 'Group', Name from TagGroup order by GroupID",
                         ('elementid', 'type', 'text'))
        # a text, as "for json path" gives on SQL Server
        return JsonResponse(json.dumps(rows), safe=False)

    with connection.cursor() as cursor:
        cursor.execute("""
                        select cast((select isnull(GroupID, 0) as elementid, 
                            'Group' as type, 
                            Name as text
                        from TagGroup for json path) as nvarchar(MAX))
                        
                        """)
        row = cursor.fetchone()

    return JsonResponse(row[0], safe=False)

@user_passes_test(checkAccess)
def group_info(request, groupid):

    if not request.user.is_authenticated:
        return render(request, 'registration/logged_out.html')

    context = {
        'title': _('Liste de groupes'),
        'groupid': groupid,
    }

    return render(request, 'taggroups/index.html', context)

@user_passes_test(checkAccess)
def group_detail(request, id):

    if not request.user.is_authenticated:
        return render(request, 'registration/logged_out.html')
    
    context = {
        'title': _('Liste de groupes'),
        'strSearch': id,
        # 'tags': tag_list
    }

    return render(request, 'taggroups/group_details.html', context)    

@user_passes_test(checkAccess)
@require_POST
def group_taglistupdate(request):
    if request.headers.get('x-requested-with') != 'XMLHttpRequest':
        return JsonResponse({'result': 'error', 'message': 'AJAX request expected'}, status=400)

    groupid = request.POST['groupid']
    tagids = [t for t in request.POST.get('tagids', '').split(',') if t.strip()]
    idstoremove = [t for t in request.POST.get('idtoremove', '').split(',') if t.strip()]

    # Reject before any write: tags cannot be removed from the default group
    if idstoremove and groupid.strip() == str(DEFAULT_GROUP_ID):
        return JsonResponse({'result': 'error',
                             'message': str(_('Tags cannot be removed from the default group.'))},
                            status=400)

    with connection.cursor() as cursor:
        add_tag = "exec dbo.CreateTagGroupTagRecord %s,%s"
        if connection.vendor == "postgresql":
            add_tag = "insert into taggrouptag (groupid, tagid) values (%s, %s) on conflict do nothing"
        for tagid in tagids:
            cursor.execute(add_tag, [groupid, tagid])
        for tagid in idstoremove:
            cursor.execute("delete from taggrouptag where groupid = %s and tagid = %s", [groupid, tagid])

    context = {
        'result': 'ok',
        'message': str(_('update done correctly'))
    }
    return HttpResponse(json.dumps(context))


class GroupListJson(LoginRequiredMixin, BaseDatatableView):
    # The model we're going to show
    model = Tags

    # define the columns that will be returned
    columns = ['selected','TagName', 'Description', 'TagID']

    # define column names that will be used in sorting
    # order is important and should be same as order of columns
    # displayed by datatables. For non sortable columns use empty
    # value like ''
    order_columns = ['selected','TagName', 'Description', 'TagID']

    # set max limit of records returned, this is used to protect our site if someone tries to attack our site
    # and make it return huge amount of data
    max_display_length = 100

    def get_initial_queryset(self):
        
        try:
            group_id = int(self.request.GET.get('get[value]', 0))
        except (TypeError, ValueError):
            group_id = 0
        return Tags.objects.extra(
            select={'selected': "SELECT count(*) from TagGroupTag where TagGroupTag.GroupID = %s and TagGroupTag.TagID = Tags.TagID"},
            select_params=(group_id,))

        # return Tags.objects.raw( )
        # return MyModel.objects.filter(something=self.kwargs['something'])

    def render_column(self, row, column):
        return super(GroupListJson, self).render_column(row, column)

    def filter_queryset(self, qs):
        # use parameters passed in GET request to filter queryset

        search = self.request.GET.get('search[value]', None)
        if search:
            qs = qs.filter(TagName__contains=search)
            

        return qs

class TagGroupUpdateContent(UpdateView):
    model = TagGroup
    form_class = TagGroupForm
    template_name = 'taggroups/group_info.html'

    def get_object(self):
        return get_object_or_404(TagGroup, GroupID=self.kwargs.get("pk"))


    @method_decorator(login_required)
    def dispatch(self, *args, **kwargs):
        if self.request.user.ConfigAccess == 0:
            return render(self.request, 'registration/logged_out.html')

        self.GroupID = kwargs['pk']
        print('search for ' + str(self.GroupID))
        return super(TagGroupUpdateContent, self).dispatch(*args, **kwargs)

    def form_valid(self, form):
        obj = form.save(commit=False)
        obj.save()   
        return HttpResponseRedirect(self.get_success_url() + str(obj.GroupID))

    def get_success_url(self):
        return reverse('group_afterupdate')   

class TagGroupDelete(DeleteView):
    model = TagGroup
    template_name = 'taggroups/group_check_delete.html'
    success_url = '/groups'

    @method_decorator(login_required)
    def dispatch(self, *args, **kwargs):
        if self.request.user.ConfigAccess == 0:
            return render(self.request, 'registration/logged_out.html')

        self.GroupID = kwargs['pk']
        # Covers both the confirmation page (GET) and the deletion (POST)
        if int(self.GroupID) == DEFAULT_GROUP_ID:
            # Go back to the group list, which displays the popup (see index.html).
            # A script also works if this response is loaded by jQuery .load()
            return HttpResponse('<script>window.location.replace("/groups/?denied=1");</script>')
        return super(TagGroupDelete, self).dispatch(*args, **kwargs)

class TagGroupCreate(CreateView):
    model = TagGroup
    form_class = TagGroupForm
    template_name = 'taggroups/group_info.html'

    @method_decorator(login_required)
    def dispatch(self, *args, **kwargs):
        if self.request.user.ConfigAccess == 0:
            return render(self.request, 'registration/logged_out.html')

        return super(TagGroupCreate, self).dispatch(*args, **kwargs)

    def form_valid(self, form):
        print("Create Tag....Saving") 
        

        obj = form.save(commit=False)
        print("Create group....Saved")
        obj.save()     

        print("create done: " + str(obj.GroupID))
        return HttpResponseRedirect(self.get_success_url() + str(obj.GroupID))
 
    def get_success_url(self):
        return reverse('group_afterupdate')   
