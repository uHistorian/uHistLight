from django import forms
from django.utils.translation import gettext_lazy as _
from django.forms import ModelForm, NumberInput, Textarea, RadioSelect, DateTimeInput, DateField, TimeField, DateTimeField, HiddenInput,ModelChoiceField
from django.contrib.admin import widgets

from django.db import connection
import json

from .models import vwEventViewer, EventViewerPopupModel


TIME_FORMAT = '%H:%M'
ACTIVE_CHOICES = [['1',_('Actif')], ['0',_('Inactif')]]

class DateInput(widgets.AdminDateWidget):
    input_type = 'date'
    autoclose = True

class TimeInput(widgets.AdminTimeWidget):
    input_type = 'time'
    format = ['%H:%M']

def GetTypeList():
    rs = []
    with connection.cursor() as cursor:
    
        cursor.execute("""                   
                        SELECT EventCode, EventType   
                        FROM   EventType order by EventType
                            
                        """)
        for row in cursor.fetchall():
            rs.append((row[0], row[1]))

    return rs 

class EventViewerForm(forms.ModelForm):

    class Meta:
        model = vwEventViewer
        fields = (  'EventID',
                    'EventCode',                    
                    'TimeStamp',
                    'EventType',
                    'StartTime',
                    'EndTime',
                    'Duration',
                    'Status',
                    'NotificationID',
                    'OtherID',
                    'ConditionString',
                    'Comments',
                    'UpdatedBy',
                    'UpdatedDT',
                    'Active'
                )

        labels = { 'EventID': _('Event ID'),
                    'EventCode': _('Code Event'), 
                    'Event Type': _('Type Event'), 
                    'TimeStamp': _('Time Stamp'),
                    'StartTime': _('Début'),
                    'EndTime': _('Fin'),
                    'Duration': _('Durée'),
                    'Status': _('Status'),
                    'NotifID': _('NotifID'),
                    'OtherID': _('Autre ID'),
                    'ConditionString': _('Conditions'),
                    'Comments': _('Commentaires'),
                    'UpdatedBy': _('Updated By'),
                    'UpdatedDT': _('Updated DT'),
                    'Active': _('Actif')
                }

        widgets = { 
                    'EventID' : NumberInput(attrs={'class':'form-control', 'style':'width:150px',  'readonly':True}),
                    'EventCode': forms.Select(attrs={'class':'form-control',  'readonly':True}),  
                    'EventType': forms.TextInput(attrs={'class':'form-control',  'readonly':True}),  
                    'TimeStamp': DateTimeInput( attrs={'class':'form-control', 'style':'width:160px',  'readonly':True}),
                    'StartTime': DateTimeInput( attrs={'class':'form-control', 'style':'width:160px',  'readonly':True}),
                    'EndTime': DateTimeInput( attrs={'class':'form-control', 'style':'width:160px',  'readonly':True}),
                    'Duration': forms.TextInput(attrs={'class':'form-control', 'style':'width:50px;','readonly':True}),                      
                    'Status': forms.TextInput(attrs={'class':'form-control', 'style':'width:50px;','readonly':True}),  
                    'ConditionString': forms.TextInput(attrs={'class':'form-control', 'style':'width:50px;'}),  
                    'NotificationID': forms.NumberInput(attrs={'class':'form-control', 'style':'width:50px;'}),  
                    'OtherID': forms.NumberInput(attrs={'class':'form-control', 'style':'width:50px;'}),  
                    'Comments': forms.Textarea(attrs={'class':'form-control', 'rows':2, 'style':'width:400px'}), 
                    'UpdatedBy': forms.TextInput(attrs={'class':'form-control', 'style':'width:50px;'}),  
                    'UpdatedDT': DateTimeInput( attrs={'class':'form-control', 'style':'width:160px',  'readonly':True}),
                    'Active': forms.Select(choices=ACTIVE_CHOICES, attrs={'class':'form-control',  'readonly':True}),
                }

        success_url = '/eventviewer/'

    def __init__(self, *args, **kwargs):
        super(EventViewerForm, self).__init__(*args, **kwargs)
        self.fields['EventCode'].widget.choices = GetTypeList()

    def clean(self):
        cleaned_data = super(EventViewerForm, self).clean()
        
class EventViewerPopupForm(forms.ModelForm):

    class Meta:
        model = vwEventViewer
        fields = (  'EventID',
                    'TimeStamp',
                    'StartTime',
                    'EndTime',
                    'Active',
                    'Comments'
                )

        labels = { 'EventID': _('Event ID'),
                   'TimeStamp': _('Time Stamp'),
                   'StartTime': _('Début'),
                   'EndTime': _('Fin'),
                   'Active': _('Actif'),
                   'Comments': _('Commentaires')
                }

        widgets = { 
                    'EventID' : NumberInput(attrs={'class':'form-control', 'style':'width:100px',  'readonly':True}),
                    'TimeStamp': DateTimeInput( format='%Y-%m-%d %H:%M:%S', attrs={'class':'form-control', 'style':'width:180px',  'readonly':True}),
                    'StartTime': DateTimeInput( format='%Y-%m-%d %H:%M:%S', attrs={'class':'form-control', 'style':'width:180px'}),
                    'EndTime': DateTimeInput( format='%Y-%m-%d %H:%M:%S', attrs={'class':'form-control', 'style':'width:180px'}),
                    'Comments': forms.Textarea(attrs={'class':'form-control', 'rows':2, 'style':'width:400px'}), 
                    'Active': forms.CheckboxInput(attrs={'class':'form-control'})
                }

        success_url = '/eventviewer/'

    def __init__(self, *args, **kwargs):
        super(EventViewerPopupForm, self).__init__(*args, **kwargs)

    def clean(self):
        cleaned_data = super(EventViewerPopupForm, self).clean()        