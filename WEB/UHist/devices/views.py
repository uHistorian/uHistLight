import logging
from functools import wraps

from django.contrib.auth.decorators import login_required, user_passes_test
from django.db import DatabaseError, connection, transaction
from django.db.models import Prefetch
from django.http import HttpResponseRedirect, JsonResponse
from django.shortcuts import get_object_or_404, render
from django.urls import reverse
from django.utils import timezone
from django.utils.decorators import method_decorator
from django.utils.html import escape
from django.utils.translation import gettext_lazy as _
from django.views.decorators.http import require_POST
from django.views.generic.edit import CreateView, DeleteView, UpdateView

from scadmin.admin import checkAccess

from .forms import DeviceForm, SensorForm
from .models import Device, Sensor

logger = logging.getLogger(__name__)


def config_access_required(view):
    """Login required, plus the configuration access right."""
    @wraps(view)
    def wrapper(request, *args, **kwargs):
        if request.user.ConfigAccess == 0:
            return render(request, 'registration/logged_out.html')
        return view(request, *args, **kwargs)
    return login_required(wrapper)


def device_limit_context():
    # The licence limit is still stored in ConfigMain.MaxModule
    with connection.cursor() as cursor:
        cursor.execute("""
                        select MaxModule,
                            (select count(DeviceID) from Device) as NumDevices
                        from ConfigMain
                        """)
        maximum, count = cursor.fetchone()

    return {'addDevice': 1 if count < maximum else 0, 'maxDevices': maximum}


def render_main(request, **extra):
    context = {**extra, 'title': _('Liste des dispositifs'), **device_limit_context()}
    return render(request, 'devices/device_main.html', context)


class PanelErrorMixin:
    """An invalid form is shown again inside the main page, not as a bare fragment."""
    panel_target = 'details'

    def post(self, request, *args, **kwargs):
        try:
            return super().post(request, *args, **kwargs)
        except DatabaseError:
            # Refused by the database: keep the user's input and log the details
            logger.exception('Database error while saving')
            self.object = None if isinstance(self, CreateView) else self.get_object()
            form = self.get_form()
            form.is_valid()
            form.add_error(None, _("L'enregistrement a échoué. Consultez le journal du serveur."))
            return self.form_invalid(form)

    def form_invalid(self, form):
        context = self.get_context_data(form=form)
        context.update(panel=self.template_name, panel_target=self.panel_target)
        return render_main(self.request, **context)


@user_passes_test(checkAccess)
def devices(request):
    return render_main(request)


@user_passes_test(checkAccess)
def device_detail(request, pk):
    return render_main(request, sType='Device', nDeviceID=pk)


@user_passes_test(checkAccess)
def sensor_detail(request, pk, sensorid):
    get_object_or_404(Sensor, DeviceID=pk, SensorID=sensorid)
    return render_main(request, sType='Sensor', nDeviceID=pk, nSensorID=sensorid)


@user_passes_test(checkAccess)
def device_data(request):
    """Data of the device / sensor treeview."""
    sensors = Prefetch('sensors', queryset=Sensor.objects.order_by('SensorID'))
    tree = []

    for device in Device.objects.order_by('DeviceID').prefetch_related(sensors):
        # The treeview renders "text" as HTML: user values must be escaped
        text = (
            f"{device.DeviceID} - {escape(device.Description or '')}"
            "<div class='pull-right btn-group btn-group-sm'>"
            f"<button class='btn btn-default' onclick='DisplayNewSensor({device.DeviceID})'>"
            "<i class='glyphicon glyphicon-save'></i></button></div>"
        )
        node = {
            'elementid': device.DeviceID,
            'deviceid': device.DeviceID,
            'icon': 'icon hub_green' if device.Active else 'icon hub',
            'type': 'Device',
            'text': text,
        }
        children = [
            {
                'elementid': s.SensorID,
                'sensorid': s.SensorID,
                'type': 'Sensor',
                'text': f"Sonde#{s.SensorID} / {escape(s.Description or '')}",
            }
            for s in device.sensors.all()
        ]
        if children:
            node['nodes'] = children
        tree.append(node)

    return JsonResponse(tree, safe=False)


@method_decorator(config_access_required, name='dispatch')
class DeviceUpdateContent(PanelErrorMixin, UpdateView):
    model = Device
    form_class = DeviceForm
    template_name = 'devices/device_detail.html'

    def form_valid(self, form):
        obj = form.save(commit=False)
        form.apply_approval(obj, self.request.user.username)
        obj.UpdatedBy = self.request.user.username
        obj.UpdatedDT = timezone.now()
        obj.save()
        return HttpResponseRedirect(reverse('device_item', args=[obj.DeviceID]))


@method_decorator(config_access_required, name='dispatch')
class DeviceCreate(PanelErrorMixin, CreateView):
    model = Device
    form_class = DeviceForm
    template_name = 'devices/device_new.html'

    def form_valid(self, form):
        obj = form.save(commit=False)
        form.apply_approval(obj, self.request.user.username)
        obj.UpdatedBy = self.request.user.username
        obj.UpdatedDT = timezone.now()
        obj.save()
        return HttpResponseRedirect(reverse('device_item', args=[obj.DeviceID]))


@method_decorator(config_access_required, name='dispatch')
class DeviceDelete(DeleteView):
    model = Device
    template_name = 'devices/device_check_delete.html'

    def get_success_url(self):
        return reverse('devices')


@method_decorator(config_access_required, name='dispatch')
class SensorUpdateContent(PanelErrorMixin, UpdateView):
    model = Sensor
    form_class = SensorForm
    template_name = 'devices/sensor_detail.html'
    panel_target = 'sensor'
    context_object_name = 'sensor'

    def get_object(self, queryset=None):
        return get_object_or_404(Sensor, DeviceID=self.kwargs['deviceid'], SensorID=self.kwargs['sensorid'])

    def form_valid(self, form):
        obj = form.save(commit=False)
        obj.UpdatedBy = self.request.user.username
        obj.UpdatedDT = timezone.now()
        obj.save()
        return HttpResponseRedirect(reverse('sensor_item', args=[obj.DeviceID_id, obj.SensorID]))


@method_decorator(config_access_required, name='dispatch')
class SensorDelete(DeleteView):
    model = Sensor
    template_name = 'devices/sensor_check_delete.html'
    context_object_name = 'sensor'

    def get_success_url(self):
        return reverse('devices')


@require_POST
@config_access_required
def add_sensor(request, id):
    device = get_object_or_404(Device, pk=id)
    label = str(_('Nouvelle sonde'))[:50]

    with transaction.atomic():
        sensor_id = Sensor.next_sensor_id(device)
        Sensor.objects.create(
            DeviceID=device,
            SensorID=sensor_id,
            # Same naming as sc_AddSensor: "<label> (deviceid,sensorid)"
            SensorName=f'{label} ({device.DeviceID},{sensor_id})'[:50],
            Description=label,
            UpdatedBy=request.user.username,
        )

    return JsonResponse({'sensorid': sensor_id})
