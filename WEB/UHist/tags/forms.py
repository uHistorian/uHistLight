from django import forms
from django.utils.translation import gettext_lazy as _
from django.forms import ModelForm, NumberInput, Textarea, RadioSelect, DateField, TimeField, DateTimeField, HiddenInput, DateTimeInput
from django.contrib.admin import widgets

from django.db import connection
import json

from .models import Tags,TagsCreate
from devices.models import Sensor


TIME_FORMAT = '%H:%M'
# RADIO_CHOICES = [['1',_('Mesuré')],['2',_('Calculé')],['3',_('Externe')],['4',_('Totalisateur')]]
DIGIT_CHOICES = [['0','0'],['1','1'],['2','2'],['3','3'],['4','4'],['5','5']]
SCAN_CHOICES = [['1',_('On')], ['0',_('Off')]]
METHOD_CHOICES = [[1,_('On')], [0,_('Off')]]
# DATATYPE_CHOICES = [['DIGITAL','DIGITAL'],['FLOAT32','FLOAT32'],['INT16','INT16'],['INT32','INT32'],['STRING','STRING']]
DATATYPE_CHOICES = [['DIGITAL','DIGITAL'],['FLOAT32','FLOAT32']]
TOTALTYPE_CHOICES = [['0',_('Aucun')],['1',_('Quotiden')],['2',_('Mensuel')],['3',_('Annuel')]]
TOTALUNIT_CHOICES = [['1',_('Seconde')],['2',_('Minute')],['3',_('Heure')],['4',_('Jour')]]

class DateInput(widgets.AdminDateWidget):
    input_type = 'date'
    autoclose = True

class TimeInput(widgets.AdminTimeWidget):
    input_type = 'time'
    format = ['%H:%M']

def GetSensorList():
    # value = SensorID (the tag is linked to the sensor by its ID)
    rs = []
    for sensor in Sensor.objects.all().order_by('SensorName'):
        rs.append((sensor.SensorID, (sensor.SensorName or "") + "; " + (sensor.Description or "")))
    rs.append(('', _('<vide>')))
    return rs 

def GetTagList(id):
    print('tag id to exclude ' + id)
    
    rs = []
    tags = Tags.objects.exclude(TagName = id)
    # tags = Tags.objects.all()
    tags = tags.order_by('TagName')
    for tag in tags:
        rs.append((tag.TagID, tag.TagName))

    rs.append((0, _('<vide>')))
    return rs 

def GetDataSourceList():
    rs = []
    with connection.cursor() as cursor:
        cursor.execute("""
                        select DataSourceID,DataSourceName From DataSource order by DataSourceID
                        """)
        for row in cursor.fetchall():
            rs.append((row[0], row[1]))

    #rs.append(('', '<vide>'))
    return rs 

def GetDigitalSet():
    rs = [] 
    with connection.cursor() as cursor:
        cursor.execute("""
                        select null as Value, '<vide>' as Text
                        union
                        select DigitalSetID as Value ,DigitalSetName As Text From DigitalSet where DigitalSetID <> 1 order by Value 
                        """)
        for row in cursor.fetchall():
            rs.append((row[0], row[1]))

    # '<vide>' first: SQL Server sorts NULL first, PostgreSQL last
    rs.sort(key=lambda choice: choice[0] is not None)
    return rs 
        

class TagForm(forms.ModelForm):

    class Meta:
        model = Tags
        fields = ('TagID', 'TagName', 'Description',  'EngUnit', 'DataType','DigitalSetID','DataSource', 'SensorID','DescriptionShort',
                    'SignalEngUnit', 'Equation', 'SignalToValueEq',
                    'Zero', 'Span', 'Typical', 'DisplayDigits','StepChange', 'LowLowLimit', 'LowLimit', 'HighLimit',
                    'HighHighLimit', 'Notes', 'ArchiveRate', 'ScanState',
                    'TotalTimeUnit','TotalSourceTagID','TotalizerType',
                    'DeadBand','DeadBandPct','DeadBandPctSwitch',
                    'ExceptionVal','ExceptionPct','ExceptionPctSwitch',
                    'InstrumentTag','TotalStartDate') 

        labels = { 'TagID': _('Tag ID'),'TagName': _('Nom Tag'), 'Description': _('Description'), 'DescriptionShort': _('Desc.Courte'),
                    'EngUnit': _('Unités'), 'DataType': _('Type Données'),'DigitalSetID': _('Digital Set'),
                    'DataSource': _('Data Source'), 'StepChange': _('Step Change'),
                    'SensorID': _('Nom Sonde'), 
                    'SignalEngUnit': _('Unité Signal'),'Equation': _('Équation'), 'SignalToValueEq': _('Équation Signal à valeur'),
                    'Zero': _('Zéro'), 'Span': _('Span'), 'Typical': _('Typique'), 'DisplayDigits': _('Digits'), 
                    'LowLowLimit': _('Bas Bas'), 'LowLimit': _('Bas'), 'HighLimit': _('Haute'),'HighHighLimit': _('Haute Haute'), 
                    'Notes': _('Notes'), 'ArchiveRate': _('Fréquence minimale d`archivage (sec)'), 'ScanState': _('Scan'),
                    'TotalTimeUnit': _('Unité de temps'),'TotalSourceTagID': _('Tag Source'),
                    'TotalizerType': _('Réinitialisation du Totalisateur'),
                    'DeadBand': _('Bande morte'),'DeadBandPct': _('Pct Bande morte'),'DeadBandPctSwitch': _(''),
                    'ExceptionVal': _('Exception'),'ExceptionPct': _('Pct Exception'),'ExceptionPctSwitch': _(''),
                    'InstrumentTag': _('Instrument Tag'), 'TotalStartDate': _('Date de début'),
        }
        widgets = { 'TagID': NumberInput(attrs={'class':'form-control', 'style':'width:50px',  'readonly':True}),
            'TagName': forms.TextInput(attrs={'class':'form-control', 'style':'width:300px'}), 
            'Description': forms.Textarea(attrs={'class':'form-control', 'rows':1, 'style':'width:600px'}), 
            'DescriptionShort': forms.Textarea(attrs={'class':'form-control', 'rows':1, 'style':'width:50'}), 
            'DataSource': forms.Select(attrs={'class':'form-control', 'style':'width:200px', 'onchange':'RefreshEquations()'}), 
            'EngUnit': forms.TextInput(attrs={'class':'form-control', 'style':'width:75px'})   ,
            'DisplayDigits': forms.Select(choices=DIGIT_CHOICES, attrs={'class':'form-control', 'style':'width:75px'}) ,
            'StepChange': forms.CheckboxInput(attrs={'class':'checkbox'}),            
            'ArchiveRate': forms.TextInput(attrs={'class':'form-control', 'style':'width:75px'}) ,
            'Notes': forms.Textarea(attrs={'class':'form-control', 'rows':5, 'style':'width:450px'}),  
            'ScanState': forms.RadioSelect(choices=SCAN_CHOICES, attrs={'class':'radio-inline'}), 
            'DataType': forms.Select(choices=DATATYPE_CHOICES, attrs={'class':'form-control', 'style':'width:100px'}) ,
            'DigitalSetID': forms.Select(attrs={'class':'form-control', 'style':'width:100px'}) ,
            'Zero': forms.TextInput(attrs={'class':'form-control', 'style':'width:75px'})   ,
            'Span': forms.TextInput(attrs={'class':'form-control', 'style':'width:75px'})   ,
            'Typical': forms.TextInput(attrs={'class':'form-control', 'style':'width:75px'})   ,
            'SignalEngUnit': forms.TextInput(attrs={'class':'form-control', 'style':'width:75px'})   ,
            'LowLowLimit': forms.TextInput(attrs={'class':'form-control', 'style':'width:75px'})   ,
            'LowLimit': forms.TextInput(attrs={'class':'form-control', 'style':'width:75px'})   ,
            'HighLimit': forms.TextInput(attrs={'class':'form-control', 'style':'width:75px'})   ,
            'HighHighLimit': forms.TextInput(attrs={'class':'form-control', 'style':'width:75px'})   ,
            'SignalToValueEq': forms.Textarea(attrs={'class':'form-control', 'rows':3, 'style':'width:450px'}),  
            'Equation': forms.Textarea(attrs={'class':'form-control', 'rows':4, 'style':'width:650px'}), 
            'TotalTimeUnit': forms.RadioSelect(choices=TOTALUNIT_CHOICES, attrs={'class':'radio-inline'}),
            'TotalizerType': forms.RadioSelect(choices=TOTALTYPE_CHOICES, attrs={'class':'radio-inline'}),
            'InstrumentTag': forms.TextInput(attrs={'class':'form-control', 'style':'width:300px'}), 
            'TotalStartDate': forms.HiddenInput(attrs={'class':'form-control', 'style':'width:200px'}),
            'DeadBand': forms.TextInput(attrs={'class':'form-control', 'style':'width:75px'}), 
            'DeadBandPct': forms.TextInput(attrs={'class':'form-control', 'style':'width:75px'}), 
            'DeadBandPctSwitch': forms.CheckboxInput(attrs={'class':'checkbox'}), 
            'ExceptionVal': forms.TextInput(attrs={'class':'form-control', 'style':'width:75px'}), 
            'ExceptionPct': forms.TextInput(attrs={'class':'form-control', 'style':'width:75px'}), 
            'ExceptionPctSwitch': forms.CheckboxInput(attrs={'class':'checkbox'}), 
            }

        success_url = '/tags/'

    def __init__(self, *args, **kwargs):
        super(TagForm, self).__init__(*args, **kwargs)
        id = self['TagName'].initial
        if id == None:
            id = ''
        print('id before filter ' + id)
        self.fields['SensorID'] = forms.TypedChoiceField(choices=GetSensorList(), coerce=int, empty_value=None, required=False,widget=forms.Select(attrs={'class':'form-control', 'style':'width:500px'}), label=_('Nom Sonde'))
        self.fields['TotalSourceTagID'] = forms.ChoiceField(choices=GetTagList(id), required=False,widget=forms.Select(attrs={'class':'form-control', 'style':'width:500px'}), label=_('Tag Source'))
        self.fields['DataSource'].widget.choices = GetDataSourceList()
        self.fields['DigitalSetID'].widget.choices = GetDigitalSet()
        # disabled fields
        self.fields['ExceptionVal'].disabled = True        
        self.fields['ExceptionPct'].disabled = True        
        self.fields['ExceptionPctSwitch'].disabled = True      

    def clean(self):
        cleaned_data = super(TagForm, self).clean()

class TagFormCreate(forms.ModelForm):

    class Meta:
        model = TagsCreate
        fields = ('TagID', 'TagName', 'Description', 'EngUnit', 'DataType','DigitalSetID','DataSource', 'SensorID','DescriptionShort',
                    'SignalEngUnit', 'Equation', 'SignalToValueEq',
                    'Zero', 'Span', 'Typical', 'DisplayDigits','StepChange', 'LowLowLimit', 'LowLimit', 'HighLimit',
                    'HighHighLimit', 'Notes', 'ArchiveRate', 'ScanState',
                    'TotalTimeUnit','TotalSourceTagID','TotalizerType',
                    'DeadBand','DeadBandPct','DeadBandPctSwitch',
                    'ExceptionVal','ExceptionPct','ExceptionPctSwitch',
                    'InstrumentTag','TotalStartDate') 

        labels = { 'TagID': _('Tag ID'),'TagName': _('Nom Tag'), 'Description': _('Description'), 'DescriptionShort': _('Desc.Courte'),
                    'EngUnit': _('Unités'), 'DataType': _('Type Données'),'DigitalSetID': _('Digital Set'),
                    'DataSource': _('Data Source'), 'StepChange': _('Step Change'),
                    'SensorID': _('Nom Sonde'), 
                    'SignalEngUnit': _('Unité Signal'),'Equation': _('Équation'), 'SignalToValueEq': _('Équation Signal à valeur'),
                    'Zero': _('Zéro'), 'Span': _('Span'), 'Typical': _('Typique'), 'DisplayDigits': _('Digits'), 
                    'LowLowLimit': _('Bas Bas'), 'LowLimit': _('Bas'), 'HighLimit': _('Haute'),'HighHighLimit': _('Haute Haute'), 
                    'Notes': _('Notes'), 'ArchiveRate': _('Fréquence minimale d`archivage (sec)'), 'ScanState': _('Scan'),
                    'TotalTimeUnit': _('Unité de temps'),'TotalSourceTagID': _('Tag Source'),
                    'TotalizerType': _('Réinitialisation du Totalisateur'),
                    'DeadBand': _('Bande morte'),'DeadBandPct': _('Pct Bande morte'),'DeadBandPctSwitch': _(''),
                    'ExceptionVal': _('Exception'),'ExceptionPct': _('Pct Exception'),'ExceptionPctSwitch': _(''),
                    'InstrumentTag': _('Instrument Tag'), 'TotalStartDate': _('Date de début'),
        }
        widgets = { 'TagID': NumberInput(attrs={'class':'form-control', 'style':'width:50px',  'readonly':True}),
            'TagName': forms.TextInput(attrs={'class':'form-control', 'style':'width:300px'}), 
            'Description': forms.Textarea(attrs={'class':'form-control', 'rows':1, 'style':'width:600px'}), 
            'DescriptionShort': forms.Textarea(attrs={'class':'form-control', 'rows':1, 'style':'width:50'}),             
            'DataSource': forms.Select(attrs={'class':'form-control', 'style':'width:200px', 'onchange':'RefreshEquations()'}), 
            'EngUnit': forms.TextInput(attrs={'class':'form-control', 'style':'width:75px'})   ,
            'DisplayDigits': forms.Select(choices=DIGIT_CHOICES, attrs={'class':'form-control', 'style':'width:75px'}) ,
            'StepChange': forms.CheckboxInput(attrs={'class':'checkbox'}),            
            'ArchiveRate': forms.TextInput(attrs={'class':'form-control', 'style':'width:75px'}) ,
            'Notes': forms.Textarea(attrs={'class':'form-control', 'rows':5, 'style':'width:450px'}),  
            'ScanState': forms.RadioSelect(choices=SCAN_CHOICES, attrs={'class':'radio-inline'}), 
            'DataType': forms.Select(choices=DATATYPE_CHOICES, attrs={'class':'form-control', 'style':'width:100px'}) ,
            'DigitalSetID': forms.Select(attrs={'class':'form-control', 'style':'width:100px'}) ,
            'Zero': forms.TextInput(attrs={'class':'form-control', 'style':'width:75px'})   ,
            'Span': forms.TextInput(attrs={'class':'form-control', 'style':'width:75px'})   ,
            'Typical': forms.TextInput(attrs={'class':'form-control', 'style':'width:75px'})   ,
            'SignalEngUnit': forms.TextInput(attrs={'class':'form-control', 'style':'width:75px'})   ,
            'LowLowLimit': forms.TextInput(attrs={'class':'form-control', 'style':'width:75px'})   ,
            'LowLimit': forms.TextInput(attrs={'class':'form-control', 'style':'width:75px'})   ,
            'HighLimit': forms.TextInput(attrs={'class':'form-control', 'style':'width:75px'})   ,
            'HighHighLimit': forms.TextInput(attrs={'class':'form-control', 'style':'width:75px'})   ,
            'SignalToValueEq': forms.Textarea(attrs={'class':'form-control', 'rows':3, 'style':'width:450px'}),  
            'Equation': forms.Textarea(attrs={'class':'form-control', 'rows':4, 'style':'width:650px'}), 
            'TotalTimeUnit': forms.RadioSelect(choices=TOTALUNIT_CHOICES, attrs={'class':'radio-inline'}),
            'TotalizerType': forms.RadioSelect(choices=TOTALTYPE_CHOICES, attrs={'class':'radio-inline'}),
            'InstrumentTag': forms.TextInput(attrs={'class':'form-control', 'style':'width:300px'}), 
            'TotalStartDate': forms.HiddenInput(attrs={'class':'form-control', 'style':'width:200px'}),
            'DeadBand': forms.TextInput(attrs={'class':'form-control', 'style':'width:75px'}), 
            'DeadBandPct': forms.TextInput(attrs={'class':'form-control', 'style':'width:75px'}), 
            'DeadBandPctSwitch': forms.CheckboxInput(attrs={'class':'checkbox'}), 
            'ExceptionVal': forms.TextInput(attrs={'class':'form-control', 'style':'width:75px'}), 
            'ExceptionPct': forms.TextInput(attrs={'class':'form-control', 'style':'width:75px'}), 
            'ExceptionPctSwitch': forms.CheckboxInput(attrs={'class':'checkbox'}), 
            }

        success_url = '/tags/'

    def __init__(self, *args, **kwargs):
        super(TagFormCreate, self).__init__(*args, **kwargs)
        id = self['TagName'].initial
        if id == None:
            id = ''
        print('id before filter ' + id)
        self.fields['SensorID'] = forms.TypedChoiceField(choices=GetSensorList(), coerce=int, empty_value=None, required=False,widget=forms.Select(attrs={'class':'form-control', 'style':'width:500px'}), label=_('Nom Sonde'))
        self.fields['TotalSourceTagID'] = forms.ChoiceField(choices=GetTagList(id), required=False,widget=forms.Select(attrs={'class':'form-control', 'style':'width:500px'}), label=_('Tag Source'))
        self.fields['DataSource'].widget.choices = GetDataSourceList()
        self.fields['DigitalSetID'].widget.choices = GetDigitalSet()
        # disabled fields
        self.fields['ExceptionVal'].disabled = True        
        self.fields['ExceptionPct'].disabled = True        
        self.fields['ExceptionPctSwitch'].disabled = True      
        
    def clean(self):
        cleaned_data = super(TagFormCreate, self).clean()
