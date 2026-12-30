from django import forms
from django.utils.translation import gettext_lazy as _
from django.forms import ModelForm, NumberInput, Textarea, RadioSelect, DateField, TimeField, DateTimeField, HiddenInput
from django.contrib.admin import widgets


from .models import TagGroup


TIME_FORMAT = '%H:%M'

class DateInput(widgets.AdminDateWidget):
    input_type = 'date'
    autoclose = True

class TimeInput(widgets.AdminTimeWidget):
    input_type = 'time'
    format = ['%H:%M']

class TagGroupForm(forms.ModelForm):


    class Meta:
        model = TagGroup
        fields = ('GroupID', 'Name')    
        labels = { 'GroupID': _('Group ID'),'Name': _('Nom')}
        widgets = { 'GroupID': NumberInput(attrs={'class':'form-control', 'style':'width:75px',  'readonly':True}),
                'Name': forms.TextInput(attrs={'class':'form-control', 'style':'width:300px'}), 
             }

        success_url = '/groups/'

        def __init__(self, *args, **kwargs):
            super(TagGroupForm, self).__init__(*args, **kwargs)
            

        def clean(self):
            cleaned_data = super(TagGroupForm, self).clean()