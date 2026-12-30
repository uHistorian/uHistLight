from django.contrib.auth.mixins import LoginRequiredMixin
from django.shortcuts import render, get_object_or_404
from django.http import HttpResponse, HttpResponseNotFound, Http404,  HttpResponseRedirect, JsonResponse
from django.core.paginator import Paginator
from django.views.decorators.csrf import csrf_protect
from django.views.generic.edit import CreateView, UpdateView, DeleteView
from django.urls import reverse_lazy, reverse
from django.contrib.auth.decorators import login_required
from django.utils.decorators import method_decorator
from django.views.decorators.csrf import csrf_protect, csrf_exempt
from django.utils.translation import gettext_lazy as _

from django_datatables_view.base_datatable_view import BaseDatatableView
from django.utils.html import escape
from django.utils import timezone

from django.db import connection
from django.db.models import Q
import json

import re

from .models import Tags,TagsList,TagsCreate
from .forms import TagForm,TagFormCreate

from django.contrib.auth.decorators import user_passes_test
from scadmin.admin import checkAccess

from tools import tools

ITEMS_PER_PAGE = 6

# Create your views here.
@user_passes_test(checkAccess)
def index(request):

    if not request.user.is_authenticated:
        return render(request, 'registration/logged_out.html')

    with connection.cursor() as cursor:
        cursor.execute(""" 
                        select MaxTag,
                            (select count(TagID) from Tags) as NumTags
                        from ConfigMain
                        """)
        
        row = cursor.fetchone() 

    bAddTag = 1 if row[1] < row[0] else 0

    context = {
        'title': _('List of Tags'),
        'addTag': bAddTag,
        'maxTags': row[0]
        # 'tags': tag_list
    }

    return render(request, 'tags/index.html', context)

@user_passes_test(checkAccess)
def tagdatagrid(request):

    if not request.user.is_authenticated:
        return render(request, 'registration/logged_out.html')

    context = {
        'title': _('List of Tags'),
        'tags': ''
    }

    return render(request, 'tags/taggrid.html', context)

def editor_display_postgresql(request):
    # "for json path" is SQL Server only: read the rows and build the same lists
    queries = {
        'mathfunctions': "select MathFunction || coalesce(Arguments, ''), MathFunction from TagPythonMathFunction",
        'calcfunctions': "select MathFunctions || coalesce(Arguments, ''), MathFunctions from TagStandardCalcLib",
        'taglist': "select TagName, TagName from Tags",
    }
    context = {'title': _('List of Tags')}
    with connection.cursor() as cursor:
        for key, query in queries.items():
            cursor.execute(query)
            context[key] = [{'value': value, 'text': text} for value, text in cursor.fetchall()]

    return render(request, 'tags/equation_editor.html', context)

def editor_display(request):

    if connection.vendor == 'postgresql':
        return editor_display_postgresql(request)

    mathfunctions = []
    with connection.cursor() as cursor:
        cursor.execute(""" 
                        select
                            (select count(*) from TagPythonMathFunction) as cnt, 
                            (SELECT (MathFunction + Arguments) as value, MathFunction as text
                            FROM   TagPythonMathFunction
                            for json path) as rw

                        """)
        
        row = cursor.fetchone()  

    if row[0] > 0:
        mathfunctions = json.loads(row[1])


    calcfunctions = []
    with connection.cursor() as cursor:
        cursor.execute(""" 
                        select
                            (select count(*) from TagStandardCalcLib) as cnt, 
                            (SELECT (MathFunctions + Arguments) as value, MathFunctions as text
                            FROM   TagStandardCalcLib
                            for json path) as rw

                        """)
        
        row = cursor.fetchone()  

    if row[0] > 0:
        calcfunctions = json.loads(row[1])

    taglist = []
    with connection.cursor() as cursor:
        cursor.execute(""" 
                        select
                            (select count(*) from Tags) as cnt, 
                            (SELECT TagName as value, TagName as text
                            FROM   Tags
                            for json path) as rw

                        """)
        
        row = cursor.fetchone()  

    if row[0] > 0:
        taglist = json.loads(row[1])

    context = {
        'title': _('List of Tags'),
        'mathfunctions': mathfunctions,
        'calcfunctions': calcfunctions,
        'taglist': taglist
    }

    return render(request, 'tags/equation_editor.html', context)

@user_passes_test(checkAccess)
def tag_detail(request, tagid):

    if not request.user.is_authenticated:
        return render(request, 'registration/logged_out.html')

    sName = ''
    if tagid:
        tag = Tags.objects.get(TagID = tagid)
        sName = tag.TagName
    
    with connection.cursor() as cursor:
        cursor.execute(""" 
                        select MaxTag,
                            (select count(TagID) from Tags) as NumTags
                        from ConfigMain
                        """)
        
        row = cursor.fetchone() 

    bAddTag = 1 if row[1] < row[0] else 0

    context = {
        'title': _('List of Tags'),
        'addTag': bAddTag,
        'maxTags': row[0],
        'tagName': sName,
        'tagid': tagid
    }

    return render(request, 'tags/index.html', context)


def is_allowed_specific_char(string):
    charRe = re.compile(r'[^a-zA-Z0-9.:_-]')
    string = charRe.search(string)
    return not bool(string)

def form_errors_response(form, **extra):
    """Validation errors as JSON (#107), shown by the page like the other messages.

    Without it, Django answers an invalid form with the HTML page: the AJAX call of
    tag_detail.html expects JSON and only shows "Un erreur est survenue".
    """
    messages = []
    for field, errors in form.errors.items():
        label = (form.fields[field].label or field) if field in form.fields else _('Formulaire')
        messages.append('{} : {}'.format(label, ' '.join(str(e) for e in errors)))
    context = {'success': 'False', 'result': '<br>'.join(escape(m) for m in messages)}
    context.update(extra)
    return JsonResponse(context, safe=False)

class TagUpdateContent(UpdateView):
    model = Tags
    form_class = TagForm
    template_name = 'tags/tag_detail.html'

    def get_object(self):
        return get_object_or_404(Tags, TagID=self.kwargs.get("pk"))


    @method_decorator(login_required)
    def dispatch(self, *args, **kwargs):
        if self.request.user.ConfigAccess == 0:
            return render(self.request, 'registration/logged_out.html')

        self.TagID = kwargs['pk']
        print('search for ' + str(self.TagID))
        return super(TagUpdateContent, self).dispatch(*args, **kwargs)

    def form_valid(self, form):
        print('before tag saving...')
        obj = form.save(commit=False)
        print('tag saving...')
        print(f"High Limit Value = {obj.HighLimit}")
        context = {
                'success': 'True',
                'result': _('Sauvegarde effectuée avec succès.')
                }

        print(obj.TagName)
        if not is_allowed_specific_char(obj.TagName):
            print('invalid name')
            context = {
                'success': 'False',
                'result': _('Le nom contient des caractères invalide.')
                }
            return JsonResponse(context, safe=False) 

        print('tag name validated...')

        if obj.TotalizerType == '':
           obj.TotalizerType = 0     

        if obj.TotalTimeUnit == '':
           obj.TotalTimeUnit = 0 

        obj.UpdatedBy = self.request.user.username
        obj.UpdatedDT = timezone.now()
        obj.save()   
        print('tag saved !!')
        
        return JsonResponse(context, safe=False) 
        # return HttpResponseRedirect(self.get_success_url() + str(obj.TagID))

    def form_invalid(self, form):
        return form_errors_response(form)

    def get_success_url(self):
        return reverse('tag_afterupdate')

class TagDelete(DeleteView):
    model = Tags
    template_name = 'tags/tag_check_delete.html'
    success_url = '/tags'

    @method_decorator(login_required)
    def dispatch(self, *args, **kwargs):
        if self.request.user.ConfigAccess == 0:
            return render(self.request, 'registration/logged_out.html')

        self.TagID = kwargs['pk']
        return super(TagDelete, self).dispatch(*args, **kwargs)

class TagCreate(CreateView):
    model = TagsCreate
    form_class = TagFormCreate
    template_name = 'tags/tag_detail.html'

    @method_decorator(login_required)
    def dispatch(self, *args, **kwargs):
        if self.request.user.ConfigAccess == 0:
            return render(self.request, 'registration/logged_out.html')

        return super(TagCreate, self).dispatch(*args, **kwargs)

    def form_valid(self, form):
        print("Create Tag....Saving") 
        obj = form.save(commit=False)

        if not is_allowed_specific_char(obj.TagName):
            print('invalid name')
            context = {
                    'success': 'False',
                    'result': _('Le nom contient des caractères invalide.'),
                    'tagid': ''
                    }
            return JsonResponse(context, safe=False) 

        print("Create Tag....Saved")
        obj.UpdatedBy = self.request.user.username
        obj.UpdatedDT = timezone.now()

        obj.save()     

        context = {
                'success': 'True',
                'result': _('Sauvegarde effectuée avec succès.'),
                'tagid': obj.TagID,
                }
        print("create done: " + str(obj.TagID))
        return JsonResponse(context, safe=False) 
        # return HttpResponseRedirect(self.get_success_url() + str(obj.TagID))

    def form_invalid(self, form):
        return form_errors_response(form, tagid='')
 
    # def get_initial(self):
    #     return {'TagID':-1}
 
    def get_success_url(self):
        return reverse('tag_afterupdate')   


class TagListJson(LoginRequiredMixin, BaseDatatableView):
    # The model we're going to show
    model = TagsList

    # define the columns that will be returned
    columns = ['TagName', 'Description', 'TagID']

    # define column names that will be used in sorting
    # order is important and should be same as order of columns
    # displayed by datatables. For non sortable columns use empty
    # value like ''
    order_columns = ['TagName', '', 'TagID']

    # set max limit of records returned, this is used to protect our site if someone tries to attack our site
    # and make it return huge amount of data
    max_display_length = 24

    def render_column(self, row, column):
        return super(TagListJson, self).render_column(row, column)

    def filter_queryset(self, qs):
        # use parameters passed in GET request to filter queryset

        search = self.request.GET.get('search[value]', None)
        if search:
            qs = qs.filter(Q(TagName__contains=search) | Q(Description__contains=search))

        return qs

def test_calcsignal(request):

    if not request.user.is_authenticated:
        return render(request, 'registration/logged_out.html')

    calcsignal = request.POST.get('SignalToValueEq', '')
    print('post equation ' + calcsignal)
    typicalvalue = request.POST.get('Typical', '')
    print('post TypicalValue ' + typicalvalue)

    # same evaluation as the interfaces (MQTT, OpenWeather): SignalEq.py, no SQL Server,
    # no shell. The Typical value is the signal.
    ok, result = tools.evaluate_signal_equation(typicalvalue, calcsignal)

    context = {
                'result': result if ok else 'ERROR ' + result
                }

    return JsonResponse(context, safe=False)


def test_equation(request):

    if not request.user.is_authenticated:
        return render(request, 'registration/logged_out.html')

    # equation = request.GET.get('get[equation]', None)
    equation = request.POST.get('Equation', '')
    print('post equation ' + equation)

    # tag = Tags.objects.get(TagID=tagid)
    # equation = tag.Equation
    # print('equation ' + equation)

    # CalcTest.py is run without a shell (sc_TestCalcWrapper / xp_cmdshell is no longer used)
    ok, result = tools.run_calc_test(equation.strip())

    context = {
                'result': result if ok else 'ERROR ' + result
                }

    return JsonResponse(context, safe=False)


def totalizer_updatevalue(request):

    if not request.user.is_authenticated:
        return render(request, 'registration/logged_out.html')

    context = {
                'result': 'Done'
                }

    print(request.POST)

    tagid =  request.POST['TagName'] 
    value = request.POST['newValue'] 

    print(f"tagid = {tagid}   value = {value}")

    if value == None:
        return JsonResponse(context, safe=False) 

    
    strSQL = """ UPDATE TagSnapshot SET Value=%s,
                    TimeStamp=GetDate()
                    WHERE TagID = (select TagID From Tags where TagName = %s)
            """

    print(f"before update tagid = {tagid}   value = {value}")
    with connection.cursor() as cursor:
        cursor.execute(strSQL, [value, tagid])

    print(f"after update tagid = {tagid}   value = {value}")
        
    return JsonResponse(context, safe=False) 