from django import forms
from django.utils.translation import gettext_lazy as _
from django.forms import ModelForm, NumberInput, Textarea, RadioSelect, DateTimeInput, DateField, TimeField, DateTimeField, HiddenInput,ModelChoiceField
from django.contrib.admin import widgets

from django.db import connection
import json

from .models import Notification, NotificationCondition
from tags.models import Tags


TIME_FORMAT = '%H:%M'
OPERATOR_CHOICES = [['','<vide>'],['>=','>='],['<=','<='],['>','>'],['<','<'],['==','=='],['!=','!=']]
CHAIN_CHOICES = [['','<vide>'],['AND','AND'],['OR','OR'],['',' ']]
UNIT_CHOICES = [['','<vide>'],['Seconds','Seconds'],['Minutes','Minutes'],['Hours','Hours'],['Days','Days']]

class DateInput(widgets.AdminDateWidget):
    input_type = 'date'
    autoclose = True

class TimeInput(widgets.AdminTimeWidget):
    input_type = 'time'
    format = ['%H:%M']

def GetPriorityList():
    rs = []
    with connection.cursor() as cursor:
        cursor.execute("select PriorityID, NotificationPriority from NotificationPriority order by PriorityID")
        for row in cursor.fetchall():
            rs.append((row[0], row[1]))
            
    rs.append(('', _('<vide>')))
    return rs 

def GetTagList():
    rs = []
    for tag in Tags.objects.all():
        rs.append((tag.TagID, tag.TagName))

    rs.append(('', _('<vide>')))
    return rs
    
def GetEventType():
    rs = []
    with connection.cursor() as cursor:
        cursor.execute("""
                        select EventCode,EventType From EventType order by EventCode
                        """)
        for row in cursor.fetchall():
            rs.append((row[0], row[1]))

    return rs 
    

class NotificationForm(forms.ModelForm):

    class Meta:
        model = Notification
        fields = ('NotificationID','NotificationName','Description','Active','Priority','EmailSubject',
                    'EmailMessage','SMSTopic','Notes','Frequency','FrequencyUnit','Resend','NextCheck','Delay','OnRaiseExec','OnEndExec','EventCode','OtherID')

        labels = {  'NotificationID': _('NotificationID'),
                    'NotificationName': _('Nom'),
                    'Description': _('Description'),  
                    'Active': _('Active'),
                    'Priority': _('Priorité'),
                    'EmailSubject': _('Object'),
                    'EmailMessage': _('Message'),
                    'SMSTopic': _('SMS Topic'),
                    'Notes': _('Notes'),
                    'Frequency': _('Fréquence'),
                    'FrequencyUnit': _('Unité'),
                    'Delay': _('Délai'),
                    'Resend': _('Ré envois'),
                    'NextCheck': _('Prochaine Validation'),
                    'OnRaiseExec': _('Exéc. au début'),
                    'OnEndExec': _('Exéc. a la fin'),
                    'EventCode': _('Type événement'),
                    'OtherID': _('Autre ID'),
                }
        widgets = { 'NotificationID' : NumberInput(attrs={'class':'form-control',  'readonly':True}),
                    'NotificationName' : forms.TextInput(attrs={'class':'form-control'}), 
                    'Description' : forms.TextInput(attrs={'class':'form-control', 'rows':1}),
                    'Active' : forms.CheckboxInput(),
                    # 'Priority': forms.Select(choices=GetPriorityList(), attrs={'class':'form-control'}) ,
                    'EmailSubject': forms.TextInput(attrs={'class':'form-control'}),  
                    'EmailMessage': forms.Textarea(attrs={'class':'form-control', 'rows':2}), 
                    'SMSTopic': forms.TextInput(attrs={'class':'form-control'}), 
                    'Notes': forms.Textarea(attrs={'class':'form-control', 'rows':2}),
                    'Frequency': NumberInput(attrs={'class':'form-control'}),
                    'FrequencyUnit': forms.Select(choices=UNIT_CHOICES, attrs={'class':'form-control'}) ,
                    'Delay': NumberInput(attrs={'class':'form-control'}),
                    'Resend': forms.CheckboxInput(),
                    # 'NextCheck': DateTimeInput(format='%d %b %H:%M', attrs={'class':'form-control',  'readonly':True}),
                    'NextCheck': DateTimeInput(attrs={'class':'form-control',  'readonly':True}),
                    'OnRaiseExec': forms.TextInput(attrs={'class':'form-control'}),  
                    'OnEndExec': forms.TextInput(attrs={'class':'form-control'}),  
                    'EventCode': forms.Select(attrs={'class':'form-control'}),  
                    'OtherID': forms.TextInput(attrs={'class':'form-control'}),  
                }

        success_url = '/notifications/'

    def __init__(self, *args, **kwargs):
        super(NotificationForm, self).__init__(*args, **kwargs)
        self.fields['EventCode'].widget.choices = GetEventType()
        self.fields['Priority'] = forms.ChoiceField(choices=GetPriorityList(),widget=forms.Select(attrs={'class':'form-control'}), label=_('Priorité'))                

    def clean(self):
        cleaned_data = super(NotificationForm, self).clean()

class NewNotificationForm(forms.ModelForm):

    class Meta:
        model = Notification
        fields = ('NotificationID','NotificationName',)

        labels = { 'NotificationID': _('NotificationID'),
                    'NotificationName': _('Nom'),                 
                }
        widgets = { 'NotificationID' : HiddenInput(attrs={'class':'form-control',  'readonly':True}),
                    'NotificationName' : forms.TextInput(attrs={'class':'form-control'}), 
                }

        success_url = '/notifications/'

        def __init__(self, *args, **kwargs):
            super(NewNotificationForm, self).__init__(*args, **kwargs)
            

        def clean(self):
            cleaned_data = super(NewNotificationForm, self).clean()

class ConditionForm(forms.ModelForm):

    class Meta:
        model = NotificationCondition
        fields = ('RecordID','NotificationID','ConditionID','ConditionName','TagID','ConditionOperator',
                    'ConditionValue','ChainOperator','Notes')

        labels = {  'RecordID': _('RecordID'),  
                    'NotificationID': _('ID'),
                    'ConditionID': _('ConditionID'),
                    'ConditionName': _('Nom'),
                    'ConditionOperator': _('Opérateur'),
                    'ConditionValue': _('Valeur'),
                    'ChainOperator': _('Opérateur suivant'),
                    'Notes': _('Notes')
                }
        widgets = { 
                    'RecordID' : HiddenInput(attrs={'class':'form-control',  'readonly':True}),
                    'NotificationID' : HiddenInput(attrs={'class':'form-control',  'readonly':True}),
                    'ConditionID' : NumberInput(attrs={'class':'form-control',  'readonly':True}),
                    'ConditionName' : forms.TextInput(attrs={'class':'form-control'}), 
                    'ConditionOperator': forms.Select(choices=OPERATOR_CHOICES, attrs={'class':'form-control'}) ,
                    'ConditionValue' : forms.TextInput(attrs={'class':'form-control'}), 
                    'ChainOperator': forms.Select(choices=CHAIN_CHOICES, attrs={'class':'form-control'}) ,
                    'Notes': forms.TextInput(attrs={'class':'form-control'}), 
                }

        success_url = '/notifications/'

    def __init__(self, *args, **kwargs):
        super(ConditionForm, self).__init__(*args, **kwargs)
        self.fields['TagID'] = forms.ChoiceField(choices=GetTagList(),widget=forms.Select(attrs={'class':'form-control'}), label=_('Tag'))

    def clean(self):
        cleaned_data = super(ConditionForm, self).clean() 
