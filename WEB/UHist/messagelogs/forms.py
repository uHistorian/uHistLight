from django import forms
from django.utils.translation import gettext_lazy as _
from django.forms import ModelForm, NumberInput, Textarea, RadioSelect, DateTimeInput, DateField, TimeField, DateTimeField, HiddenInput,ModelChoiceField
from django.contrib.admin import widgets

from django.db import connection
import json

from .models import MessageLog


TIME_FORMAT = '%H:%M'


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
                        SELECT MessageCode, Description
                        FROM   MessageType order by MessageCode
                            
                        """)
        for row in cursor.fetchall():
            rs.append((row[0], row[1]))

    return rs 


def GetProgramModeList():
    rs = []
    with connection.cursor() as cursor:
        cursor.execute("""
                        select ProgramName From MessageProgram order by ProgramName
                        """)
        for row in cursor.fetchall():
            rs.append((row[0], row[0]))

    rs.append(('*', _('<Tous les types XXX>')))
    return rs 

class MessageLogForm(forms.ModelForm):

    class Meta:
        model = MessageLog
        fields = (  'MessageID',
                    'AppName',
                    'MessageCode',
                    'TimeStamp',
                    'MessageLog'
                )

        labels = { 'MessageID': _('Message ID'),
                    'AppName': _('Application'), 
                    'MessageCode': _('Code Message'),
                    'TimeStamp': _('Time Stamp'),
                    'MessageLog': _('Message')
                }

        widgets = { 
                    'MessageID' : NumberInput(attrs={'class':'form-control', 'style':'width:150px',  'readonly':True}),
                    'MessageCode': forms.Select(attrs={'class':'form-control',  'readonly':True}),  
                    'TimeStamp': DateTimeInput( attrs={'class':'form-control', 'style':'width:200px',  'readonly':True}),
                    'MessageLog': forms.Textarea(attrs={'class':'form-control', 'rows':5, 'style':'width:600px',  'readonly':True}), 
                }

        success_url = '/messagelogs/'

    def __init__(self, *args, **kwargs):
        super(MessageLogForm, self).__init__(*args, **kwargs)
        self.fields['MessageCode'].widget.choices = GetTypeList()
        self.fields['AppName'] = forms.ChoiceField(choices=GetProgramModeList(), required=False, widget=forms.Select(attrs={'class':'form-control', 'style':'width:400px'}),label=_('Application'))
        

    def clean(self):
        cleaned_data = super(MessageLogForm, self).clean()