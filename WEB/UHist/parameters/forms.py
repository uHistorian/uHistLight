from django import forms
from django.utils.translation import gettext_lazy as _
from django.forms import ModelForm, NumberInput, Textarea, TextInput, DateInput
from django.forms import HiddenInput
from django.forms import PasswordInput
from django.contrib.admin import widgets

from django.db import connection

from tags.models import Tags
from .models import ConfigEmail, ConfigMain

def GetTagList():
    rs = []
    tags = Tags.objects.all()
    tags = tags.order_by('TagName')
    for tag in tags:
        rs.append((tag.TagID, tag.TagName))

    rs.append((-1, _('<vide>')))
    return rs 

class DateInput(forms.DateInput):
    input_type = 'date'

class ConfigMainForm(forms.ModelForm):

    class Meta:
        model = ConfigMain
        fields = ('ID', 'ClientName', 'ContactName', 'ContactPhone', 'ContactEmail',
                    'MaxTag', 'MaxModule', 'ClientTagPrefix',
                    # Longitude, Latitude and OpenWeatherAPIKey: moved to the OpenWeather
                    # interface instances (Parameters > Interface Open Weather)
                    # 'ReleaseDate', 'ReleaseVersion', 'Longitude', 'Latitude', 'OpenWeatherAPIKey'
                )

        labels = { 'ID': _('ID'),
                    'ClientName': _('Client'), 
                    'ContactName': _('Contact'), 
                    'ContactPhone': _('Téléphone'), 
                    'ContactEmail': _('Courriel'),
                    'MaxTag': _('Nombre de tag maximum'), 
                    'MaxModule': _('Nombre de dispositifs maximum'), 
                    'ClientTagPrefix': _('Tag préfixe'), 
                    # 'ReleaseDate': _('Date de relâche'), 
                    # 'ReleaseVersion': _('Version de relâche'), 
                    # 'OpenWeatherAPIKey': _('Clé API de Open Weather')
                }
        widgets = { 
                    'ID' : HiddenInput(attrs={'class':'form-control', 'style':'width:75px',  'readonly':True}),
                    'ClientName': forms.TextInput(attrs={'class':'form-control', 'style':'width:400px'}), 
                    'ContactName': forms.TextInput(attrs={'class':'form-control', 'style':'width:400px'}), 
                    'ContactPhone': forms.TextInput(attrs={'class':'form-control', 'style':'width:200px'}),  
                    'ContactEmail': forms.TextInput(attrs={'class':'form-control', 'style':'width:400px'}), 
                    'MaxTag': NumberInput(attrs={'class':'form-control', 'style':'width:75px',  'readonly':True}),
                    'MaxModule': NumberInput(attrs={'class':'form-control', 'style':'width:75px',  'readonly':True}), 
                    'ClientTagPrefix': forms.TextInput(attrs={'class':'form-control', 'style':'width:100px'}), 
                    # 'ReleaseDate': DateInput(attrs={'class':'form-control', 'style':'width:200px',  'readonly':True}), 
                    # 'ReleaseVersion': forms.TextInput(attrs={'class':'form-control', 'style':'width:100px',  'readonly':True}),  
                    # 'OpenWeatherAPIKey': forms.TextInput(attrs={'class':'form-control', 'style':'width:300px'}) 
                }

        success_url = '/parameters/'

    def __init__(self, *args, **kwargs):
        super(ConfigMainForm, self).__init__(*args, **kwargs)
        #print('init ConfigMain form')

    def clean(self):
        cleaned_data = super(ConfigMainForm, self).clean()
        #print('clean ConfigMain form')

class EmailSectionForm(forms.ModelForm):
    """Fields of the Email section only: the other columns are left untouched."""

    class Meta:
        model = ConfigEmail
        fields = ('EmailFrom', 'SMTPServer', 'SMTPPort', 'SMTPUser', 'SMTPPassword')

        labels = { 'EmailFrom': _('Courriel de'),
                    'SMTPServer': _('SMTP Serveur'),
                    'SMTPPort': _('SMTP Port'),
                    'SMTPUser': _('SMTP Utilisateur'),
                    'SMTPPassword': _('SMTP Mot de passe'),
                }
        widgets = { 'EmailFrom': forms.TextInput(attrs={'class':'form-control'}),
                    'SMTPServer': forms.TextInput(attrs={'class':'form-control'}),
                    'SMTPPort': NumberInput(attrs={'class':'form-control'}),
                    'SMTPUser': forms.TextInput(attrs={'class':'form-control'}),
                    # the stored password is never sent back to the browser; "new-password"
                    # keeps the browser from filling in the password of the site  (27DEC2026)
                    'SMTPPassword': PasswordInput(attrs={'class':'form-control', 'autocomplete':'new-password'}),
                }

    def __init__(self, *args, **kwargs):
        super().__init__(*args, **kwargs)
        if self.instance.SMTPPassword:
            self.fields['SMTPPassword'].widget.attrs['placeholder'] = '••••••••'

    def clean_SMTPPassword(self):
        # field left empty: the password already stored is kept
        return self.cleaned_data.get('SMTPPassword') or self.instance.SMTPPassword


class WatchdogConfigForm(forms.ModelForm):
    """Fields of the WatchDog section only: the other columns are left untouched."""

    class Meta:
        model = ConfigEmail
        fields = ('EmailSubject', 'EmailMessage', 'SMSTopic', 'SubjectPrefix',
                  'WatchDogFrequency', 'WatchDogModule', 'WatchDogTag')

        labels = { 'EmailSubject': _('Objet'),
                    'EmailMessage': _('Message'),
                    'SMSTopic': _('SMS Topic'),
                    'SubjectPrefix': _('Préfixe de l\'objet'),
                    'WatchDogFrequency': _('Fréquence d\'exécution (minutes)'),
                    'WatchDogModule': _('Valider les dispositifs'),
                    'WatchDogTag': _('Valider les tags'),
                }
        widgets = { 'EmailSubject': forms.TextInput(attrs={'class':'form-control'}),
                    'EmailMessage': forms.TextInput(attrs={'class':'form-control'}),
                    'SMSTopic': forms.TextInput(attrs={'class':'form-control'}),
                    'SubjectPrefix': forms.TextInput(attrs={'class':'form-control'}),
                    'WatchDogFrequency': NumberInput(attrs={'class':'form-control', 'min':1, 'style':'width:120px'}),
                    'WatchDogModule': forms.CheckboxInput(),
                    'WatchDogTag': forms.CheckboxInput(),
                }
