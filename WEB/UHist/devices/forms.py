import re

from django import forms
from django.core.validators import validate_ipv4_address
from django.db import connection
from django.utils import timezone
from django.utils.translation import gettext_lazy as _

from .models import Device, Sensor


def GetTypeList():
    # Lookup table of the device types (formerly ModuleType)
    with connection.cursor() as cursor:
        cursor.execute("select DeviceType from DeviceType order by DeviceType")
        rs = [(row[0], row[0]) for row in cursor.fetchall()]
    rs.append(('', _('<vide>')))
    return rs


def GetSensorTypeList():
    with connection.cursor() as cursor:
        cursor.execute("select SensorType from SensorType order by SensorType")
        rs = [(row[0], row[0]) for row in cursor.fetchall()]
    return [('', _('<vide>'))] + rs


def KeepCurrentValue(choices, value):
    # Never lose a stored value that is missing from the lookup table
    if value and value not in [c[0] for c in choices]:
        choices.append((value, value))
    return choices


class DeviceForm(forms.ModelForm):

    Approved = forms.BooleanField(required=False, label=_('Approuvé'))

    class Meta:
        model = Device
        fields = ('Description', 'DeviceName', 'DeviceManufacturer', 'DeviceType',
                  'IPAddress', 'MacAddress', 'Active')

        labels = {'Description': _('Description'), 'DeviceName': _('Identifiant du dispositif'),
                  'DeviceManufacturer': _('Fabricant'), 'DeviceType': _('Type de dispositif'),
                  'IPAddress': _('Adresse IP'), 'MacAddress': _('Adresse MAC'), 'Active': _('Actif')}

        widgets = {'Description': forms.Textarea(attrs={'class': 'form-control', 'rows': 2, 'tabindex': 0}),
                   'DeviceName': forms.TextInput(attrs={'class': 'form-control'}),
                   'DeviceManufacturer': forms.TextInput(attrs={'class': 'form-control'}),
                   'DeviceType': forms.Select(attrs={'class': 'form-control'}),
                   'IPAddress': forms.TextInput(attrs={'class': 'form-control'}),
                   'MacAddress': forms.TextInput(attrs={'class': 'form-control', 'placeholder': 'AA:BB:CC:DD:EE:FF'})}

    def __init__(self, *args, **kwargs):
        super().__init__(*args, **kwargs)
        self.fields['DeviceType'].widget.choices = KeepCurrentValue(GetTypeList(), self.instance.DeviceType)
        self.fields['Approved'].initial = self.instance.ApprovedDT is not None

    def clean_DeviceName(self):
        # sc_getDevice identifies a device by its name, not case sensitive
        # (__iexact: PostgreSQL compares exact values otherwise)
        value = self.cleaned_data['DeviceName']
        if 'DeviceName' in self.changed_data and \
                Device.objects.filter(DeviceName__iexact=value).exclude(pk=self.instance.pk).exists():
            raise forms.ValidationError(_('Cet identifiant est déjà utilisé.'))
        return value

    def clean_IPAddress(self):
        value = self.cleaned_data.get('IPAddress')
        # An unchanged legacy value (ex.: a host name) is accepted
        if value and 'IPAddress' in self.changed_data:
            try:
                validate_ipv4_address(value)
            except forms.ValidationError:
                raise forms.ValidationError(_('Adresse IP invalide.'))
        return value

    def clean_MacAddress(self):
        value = (self.cleaned_data.get('MacAddress') or '').strip()
        if not value:
            return None
        digits = re.sub(r'[:\-.\s]', '', value).upper()
        if not re.fullmatch(r'[0-9A-F]{12}', digits):
            raise forms.ValidationError(_('Adresse MAC invalide.'))
        return ':'.join(digits[i:i + 2] for i in range(0, 12, 2))

    def apply_approval(self, device, username):
        # Keep the original approver when the device was already approved
        if not self.cleaned_data['Approved']:
            device.ApprovedBy = None
            device.ApprovedDT = None
        elif device.ApprovedDT is None:
            device.ApprovedBy = username
            device.ApprovedDT = timezone.now()


class SensorForm(forms.ModelForm):

    class Meta:
        model = Sensor
        fields = ('SensorName', 'Description', 'SensorType', 'UnitOfMeasure', 'Notes')

        labels = {'SensorName': _('Nom sonde'), 'Description': _('Description'),
                  'SensorType': _('Type sonde'), 'UnitOfMeasure': _('Unité de mesure'),
                  'Notes': _('Notes')}

        widgets = {'SensorName': forms.TextInput(attrs={'class': 'form-control'}),
                   'Description': forms.TextInput(attrs={'class': 'form-control'}),
                   'SensorType': forms.Select(attrs={'class': 'form-control'}),
                   'UnitOfMeasure': forms.TextInput(attrs={'class': 'form-control'}),
                   'Notes': forms.Textarea(attrs={'class': 'form-control', 'rows': 4})}

    def __init__(self, *args, **kwargs):
        super().__init__(*args, **kwargs)
        self.fields['SensorType'].widget.choices = KeepCurrentValue(GetSensorTypeList(), self.instance.SensorType)
