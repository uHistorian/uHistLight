from django.views.decorators.http import require_POST
from django.shortcuts import render, get_object_or_404
from django.http import HttpResponse, HttpResponseNotFound, Http404,  HttpResponseRedirect, JsonResponse
from django.views.decorators.csrf import csrf_protect, csrf_exempt
from django.views.generic.edit import CreateView, UpdateView, DeleteView
from django.views.generic.list import ListView
from django.urls import reverse_lazy, reverse
from django.contrib.auth.decorators import login_required
from django.utils.decorators import method_decorator
from django.utils.translation import gettext_lazy as _, gettext
from functools import wraps

from django.utils import timezone

from django.db import connection, transaction
import json

from .models import ConfigEmail, Contact, ContactSMSProvider, ConfigMain, ConfigDigital, ConfigDigitalState
from .forms import ConfigMainForm, EmailSectionForm, WatchdogConfigForm
from tags.models import Tags
from UHist.pgjson import json_rows

from django.contrib.auth.decorators import user_passes_test
from scadmin.admin import checkAccess

from tools import tools

# Create your views here.
@user_passes_test(checkAccess)
def index(request):

    if not request.user.is_authenticated:
        return render(request, 'registration/logged_out.html')

    context = {
        'title': '',
    }

    return render(request, 'parameters/parameters_main.html', context)

class JsonErrorsMixin:
    def form_invalid(self, form):
        messages = []
        for name, errors in form.errors.items():
            label = form.fields[name].label if name in form.fields else ''
            messages.append(('%s : ' % label if label else '') + ' '.join(errors))
        return JsonResponse({'result': 'error', 'error': 1,
                             'errormessage': ' | '.join(messages),
                             'fields': list(form.errors)})

class WatchDogUpdateContent(JsonErrorsMixin, UpdateView):
    model = ConfigEmail
    form_class = WatchdogConfigForm
    template_name = 'parameters/watchdog_config.html'

    def get_object(self):
        return get_object_or_404(ConfigEmail, ID=1)


    @method_decorator(login_required)
    def dispatch(self, *args, **kwargs):
        if self.request.user.ConfigAccess == 0:
            return render(self.request, 'registration/logged_out.html')

        self.ID = 1
        print('search for watchdog ' + str(self.ID))
        return super(WatchDogUpdateContent, self).dispatch(*args, **kwargs)

    def form_valid(self, form):
        print('start save watchdog ')
        obj = form.save(commit=False)
        print('will try to save watchdog ' + str(obj.ID))
        obj.UpdatedBy = self.request.user.username
        obj.UpdatedDT = timezone.now()
        print('watchdog saved')
        obj.save()   

        #return HttpResponseRedirect(self.get_success_url())
        context = {
                'result': 'ok',
                'error': 0,
                'errormessage':''
            }

        return HttpResponse(json.dumps(context))

    def get_success_url(self):
        return reverse('parameters')   

class SiteUpdateContent(JsonErrorsMixin, UpdateView):
    model = ConfigMain
    form_class = ConfigMainForm
    template_name = 'parameters/site_config.html'

    # Only the columns of this page are read and written: columns that no longer
    # exist in ConfigMain (e.g. Longitude, Latitude, OpenWeatherAPIKey) are never queried.
    columns = ('ID', 'ClientName', 'ContactName', 'ContactPhone', 'ContactEmail',
               'MaxTag', 'MaxModule', 'ClientTagPrefix')

    def get_object(self):
        return get_object_or_404(ConfigMain.objects.only(*self.columns), ID=1)


    @method_decorator(login_required)
    def dispatch(self, *args, **kwargs):
        if self.request.user.ConfigAccess == 0:
            return render(self.request, 'registration/logged_out.html')

        self.ID = 1
        print('search for parameters ' + str(self.ID))
        return super(SiteUpdateContent, self).dispatch(*args, **kwargs)

    def form_valid(self, form):
        try:
            print('start save site ')
            obj = form.save(commit=False)
            print('will try to save parameters ' + str(obj.ID))
            obj.UpdatedBy = self.request.user.username
            obj.UpdatedDT = timezone.now()
            print('site saved')

            obj.save(update_fields=[c for c in self.columns if c != 'ID'] + ['UpdatedBy', 'UpdatedDT'])
            context = {
                'result': 'ok',
                'error': 0,
                'errormessage':''
                }
        except:
            context = {
                'result': 'error',
                'error': 1,
                'errormessage':'Cannot be saved.'
                }

        return HttpResponse(json.dumps(context))

    def get_success_url(self):
        return reverse('parameters')   

@user_passes_test(checkAccess)
def parameter_types(request):

    if not request.user.is_authenticated:
        return render(request, 'registration/logged_out.html')

    if connection.vendor == 'postgresql':
        rows = json_rows('select parametertype, paramtypedescription from parametertype '
                         'where active = 1 order by parametertype', ('elementid', 'text'))
        return JsonResponse(json.dumps(rows), safe=False)

    with connection.cursor() as cursor:
        cursor.execute("""
                    select cast(
                    (select ParameterType.ParameterType as elementid,
                        ParamTypeDescription as text
                    from ParameterType where Active = 1
                    -- sections handled by parameter_type() only (6 = OpenWeather, 7 = MQTT interfaces, 8 = services)
                    and ParameterType.ParameterType in (1,2,3,4,5,6,7,8) for json auto
                    ) as nvarchar(MAX))
                                        
                    """)
        row = cursor.fetchone()

    return JsonResponse(row[0], safe=False)

@user_passes_test(checkAccess)
def parameter_type(request, pk):

    if not request.user.is_authenticated:
        return render(request, 'registration/logged_out.html')
    
    context = {
        'title': _('Parameters'),
    }

    if pk == 1:
        return HttpResponseRedirect('/parameters/parameter/updatesitecontent/')

    if pk == 2:
        return HttpResponseRedirect('/parameters/parameter/updateemailcontent/') 

    if pk == 3:
        return HttpResponseRedirect('/parameters/parameter/updatewatchdogcontent/')

    if pk == 4:
        return render(request, 'parameters/contact_config.html', context)

    if pk == 5:
        return render(request, 'parameters/digital_config.html', context)

    if pk == 6:
        return render(request, 'parameters/interface_openweather_config.html', context)

    if pk == 8:
        return render(request, 'parameters/services_config.html', context)

    if pk == 7:
        return render(request, 'parameters/interface_mqtt_config.html', context)

    return HttpResponseNotFound()

class EmailUpdateContent(JsonErrorsMixin, UpdateView):
    model = ConfigEmail
    form_class = EmailSectionForm
    template_name = 'parameters/email_config.html'

    def get_object(self):
        return get_object_or_404(ConfigEmail, ID=1)


    @method_decorator(login_required)
    def dispatch(self, *args, **kwargs):
        if self.request.user.ConfigAccess == 0:
            return render(self.request, 'registration/logged_out.html')

        self.ID = 1
        print('search for parameters ' + str(self.ID))
        return super(EmailUpdateContent, self).dispatch(*args, **kwargs)

    def form_valid(self, form):
        print('start save parameters ')
        obj = form.save(commit=False)
        print('will try to save parameters ' + str(obj.ID))
        obj.UpdatedBy = self.request.user.username
        obj.UpdatedDT = timezone.now()
        print('parameters saved')
        obj.save()

        context = {
                'result': 'ok',
                'error': 0,
                'errormessage':''
            }

        return HttpResponse(json.dumps(context))

    def get_success_url(self):
        return reverse('parameters')  

# ----------------------------------------------------------------------------
# Digital sets
# A digital set (table DigitalSet) owns several states (table DigitalSetState):
# an integer value and its label. Tags.DigitalSetID holds the DigitalSetID.
# ----------------------------------------------------------------------------

NAME_MAX_LENGTH = 50
INT_MIN, INT_MAX = -2147483648, 2147483647


def json_error(message, status=400, **extra):
    return JsonResponse({'result': 'error', 'errormessage': str(message), **extra}, status=status)


def config_access(view):
    """Logged in user with access to the configuration."""
    @wraps(view)
    def wrapper(request, *args, **kwargs):
        if not request.user.is_authenticated or request.user.ConfigAccess == 0:
            return json_error(gettext('Accès refusé.'), status=403)
        return view(request, *args, **kwargs)
    return wrapper


# ----------------------------------------------------------------------------
# Interface instances (DataSourceInstance), see interfaces.py
# ----------------------------------------------------------------------------

from . import interfaces
(interface_list, interface_detail, interface_save,
 interface_service, interface_delete) = interfaces.make_views(config_access)

# uHistorian services (section 8), see services.py
from . import services
services_list, service_action = services.make_views(config_access)


def tags_using(digitalset_id):
    """Names of the tags assigned to a digital set."""
    return list(Tags.objects.filter(DigitalSetID=digitalset_id)
                .order_by('TagName').values_list('TagName', flat=True))


# ----------------------------------------------------------------------------
# Contacts
# ----------------------------------------------------------------------------

CONTACT_FIELDS = ('ContactName', 'ContactEmail', 'ContactSMS', 'SMSProvider')


def sms_providers():
    """Providers offered for the Texto of a contact (table ContactSMSProvider).

    'value' is what Contact.SMSProvider stores: the e-mail extension of the provider
    (UHistLib builds <number>@<extension>), or a special value such as a_Pushover."""
    rows = (ContactSMSProvider.objects.exclude(EmailExtension__isnull=True).exclude(EmailExtension='')
            .order_by('ProviderName', 'ProviderID'))
    return [{'name': p.ProviderName or p.EmailExtension, 'value': p.EmailExtension} for p in rows]


@config_access
def contact_list(request):
    contacts = Contact.objects.order_by('ContactName', 'ContactID')
    return JsonResponse({'providers': sms_providers(),
                         'contacts': [{'id': c.ContactID,
                                       'name': c.ContactName or '',
                                       'email': c.ContactEmail or '',
                                       'sms': c.ContactSMS or '',
                                       'provider': c.SMSProvider or '',
                                       'errormail': bool(c.SendErrorMail)} for c in contacts]})


@require_POST
@config_access
def contact_save(request):
    try:
        data = json.loads(request.body)
        contact_id = None if data.get('id') is None else int(data['id'])
        values = [str(data.get(key) or '').strip() for key in ('name', 'email', 'sms', 'provider')]
        errormail = data.get('errormail') is True
    except (ValueError, TypeError, AttributeError):
        return json_error(gettext('Données invalides.'))

    if not values[0]:
        return json_error(gettext('Le nom du contact est obligatoire.'))
    if any(len(value) > NAME_MAX_LENGTH for value in values):
        return json_error(gettext('Les champs d\'un contact sont limités à 50 caractères.'))

    # Texto: a number needs its provider, and the provider must be one of the table
    # (or the value the contact already has, so that an old contact can still be saved)
    sms, provider = values[2], values[3]
    if sms and not provider:
        return json_error(gettext('Choisissez le fournisseur Texto.'))
    if provider:
        current = ''
        if contact_id is not None:
            current = Contact.objects.filter(ContactID=contact_id).values_list('SMSProvider', flat=True).first() or ''
        if provider != current and provider not in {p['value'] for p in sms_providers()}:
            return json_error(gettext('Fournisseur Texto inconnu.'))

    with transaction.atomic():
        if contact_id is None:
            # the row is created only when the new contact is saved
            with connection.cursor() as cursor:
                cursor.execute("select sc_addcontact()" if connection.vendor == 'postgresql'
                               else "exec sc_AddContact")
                contact_id = cursor.fetchone()[0]

        contact = Contact.objects.filter(ContactID=contact_id).first()
        if contact is None:
            return json_error(gettext('Ce contact n\'existe plus.'), status=404)

        for field, value in zip(CONTACT_FIELDS, values):
            setattr(contact, field, value)
        contact.SendErrorMail = errormail
        contact.UpdatedBy = request.user.username
        contact.UpdatedDT = timezone.now()
        contact.save(update_fields=CONTACT_FIELDS + ('SendErrorMail', 'UpdatedBy', 'UpdatedDT'))

    return JsonResponse({'result': 'ok', 'id': contact.ContactID})


@require_POST
@config_access
def contact_delete(request, pk):
    with connection.cursor() as cursor:
        cursor.execute("delete from Contact where ContactID = %s", [pk])
    return JsonResponse({'result': 'ok'})


@config_access
def digitalset_list(request):
    # DigitalSetID <= 0 is reserved (no digital set)
    sets = ConfigDigital.objects.filter(DigitalSetID__gt=0).order_by('DigitalSetID')
    return JsonResponse({'sets': [{'id': d.DigitalSetID,
                                   'name': d.DigitalSetName,
                                   'protected': bool(d.Protected)} for d in sets]})


@config_access
def digitalset_detail(request, pk):
    dset = get_object_or_404(ConfigDigital, DigitalSetID=pk, DigitalSetID__gt=0)
    states = ConfigDigitalState.objects.filter(DigitalSetID=pk).order_by('DigitalSetStateID')
    return JsonResponse({'id': dset.DigitalSetID,
                         'name': dset.DigitalSetName,
                         'protected': bool(dset.Protected),
                         'tags': tags_using(pk),
                         'states': [{'value': st.DigitalSetStateID,
                                     'name': st.DigitalSetStateName} for st in states]})


def read_digitalset(request):
    """Validate the posted JSON. Returns (id or None, name, [(value, name)])."""
    try:
        data = json.loads(request.body)
        set_id = None if data.get('id') is None else int(data['id'])
        name = str(data.get('name') or '').strip()
        rows = [(str(row.get('value', '')).strip(), str(row.get('name') or '').strip())
                for row in data.get('states') or []]
    except (ValueError, TypeError, AttributeError):
        raise ValueError(gettext('Données invalides.'))

    if not name:
        raise ValueError(gettext('Le nom du digital set est obligatoire.'))
    if len(name) > NAME_MAX_LENGTH:
        raise ValueError(gettext('Le nom du digital set est limité à 50 caractères.'))
    if not rows:
        raise ValueError(gettext('Ajoutez au moins un état.'))

    states = {}
    for value, label in rows:
        try:
            number = int(value)
        except ValueError:
            raise ValueError(gettext('Chaque valeur doit être un nombre entier.'))
        if not INT_MIN <= number <= INT_MAX:
            raise ValueError(gettext('Valeur hors limites.'))
        if number in states:
            raise ValueError(gettext('La valeur %(value)s est utilisée plus d\'une fois.') % {'value': number})
        if not label:
            raise ValueError(gettext('Chaque état doit avoir un nom.'))
        if len(label) > NAME_MAX_LENGTH:
            raise ValueError(gettext('Le nom d\'un état est limité à 50 caractères.'))
        states[number] = label

    return set_id, name, sorted(states.items())


@require_POST
@config_access
def digitalset_save(request):
    try:
        set_id, name, states = read_digitalset(request)
    except ValueError as error:
        return json_error(error)

    # the set and its states are saved together, or not at all
    with transaction.atomic():
        if set_id is None:
            dset = None
        else:
            dset = ConfigDigital.objects.filter(DigitalSetID=set_id, DigitalSetID__gt=0).first()
            if dset is None:
                return json_error(gettext('Ce digital set n\'existe plus.'), status=404)
            if dset.Protected:
                return json_error(gettext('Ce digital set est protégé.'), status=409)

        others = ConfigDigital.objects.filter(DigitalSetName__iexact=name)
        if set_id is not None:
            others = others.exclude(DigitalSetID=set_id)
        if others.exists():
            return json_error(gettext('Un digital set porte déjà ce nom.'), status=409)

        if dset is None:
            last = ConfigDigital.objects.order_by('-DigitalSetID').first()
            next_id = max(last.DigitalSetID if last else 0, 0) + 1
            dset = ConfigDigital.objects.create(DigitalSetID=next_id, DigitalSetName=name, Protected=False)
        else:
            dset.DigitalSetName = name
            dset.save(update_fields=['DigitalSetName'])

        # replace the states: nothing references DjangoKey, tags use DigitalSetID
        ConfigDigitalState.objects.filter(DigitalSetID=dset.DigitalSetID).delete()
        for value, label in states:
            ConfigDigitalState.objects.create(DigitalSetID=dset,
                                              DigitalSetStateID=value,
                                              DigitalSetStateName=label)

    return JsonResponse({'result': 'ok', 'id': dset.DigitalSetID})


@require_POST
@config_access
def digitalset_delete(request, pk):
    with transaction.atomic():
        dset = ConfigDigital.objects.filter(DigitalSetID=pk, DigitalSetID__gt=0).first()
        if dset is None:
            return json_error(gettext('Ce digital set n\'existe plus.'), status=404)
        if dset.Protected:
            return json_error(gettext('Ce digital set est protégé.'), status=409)

        # a digital set assigned to a tag cannot be deleted
        tags = tags_using(pk)
        if tags:
            return json_error(gettext('Ce digital set est utilisé par des tags.'), status=409, tags=tags)

        ConfigDigitalState.objects.filter(DigitalSetID=pk).delete()
        dset.delete()

    return JsonResponse({'result': 'ok'})
