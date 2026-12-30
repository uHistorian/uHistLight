from django.contrib import admin
from django.contrib.auth import get_user_model
from django.contrib.auth.admin import UserAdmin
from django.contrib.auth.forms import ReadOnlyPasswordHashField
from django.db import connection
from django.contrib.auth.forms import PasswordChangeForm

from django import forms
from django.utils.translation import gettext_lazy as _
from .models import SCUser

from django.contrib.auth.decorators import user_passes_test


def checkAccess(user):
    # Anonymous users have no ConfigAccess attribute: never raise, just deny
    return bool(user.is_authenticated and user.ConfigAccess == 1)

class SCUserChangePwdForm(PasswordChangeForm):
    pass

class SCUserCreationForm(forms.ModelForm):
    """A form for creating new users. Includes all the required
    fields, plus a repeated password."""
    password1 = forms.CharField(label=_('Password'), widget=forms.PasswordInput)
    password2 = forms.CharField(label=_('Password confirmation'), widget=forms.PasswordInput)

    class Meta:
        model = SCUser
        fields = ['first_name', 'last_name']

    def clean_password2(self):
        # Check that the two password entries match
        password1 = self.cleaned_data.get("password1")
        password2 = self.cleaned_data.get("password2")
        if password1 and password2 and password1 != password2:
            raise forms.ValidationError("Passwords don't match")
        return password2

    def save(self, commit=True):
        # Save the provided password in hashed format
        user = super().save(commit=False)
        user.set_password(self.cleaned_data["password1"])
        
        # The SQL Server login is no longer created from Django (one SQL account per component).
        if commit:
            user.save()
        return user

class SCUserChangeForm(forms.ModelForm):
    """A form for updating users. Includes all the fields on
    the user, but replaces the password field with admin's
    password hash display field.
    """
    # password = ReadOnlyPasswordHashField()
    exclude = ('password',)
    fieldsets = (
        ('Personal info', {'fields': ('full_name', 'email', 'password')}),
        ('Important dates', {'fields': ('last_login', 'date_joined')}),
        ('Permissions', {'fields': ('WriteAccess', 'ReadAccess', 'ConfigAccess','is_active', 'is_staff', 'is_superuser')}),
    )

    class Meta:
        model = SCUser
        fields = ['first_name', 'last_name']

    def clean_password(self):
        # Regardless of what the user provides, return the initial value.
        # This is done here, rather than on the field, because the
        # field does not have access to the initial value
        return self.initial["password"]

class SCUserAdmin(UserAdmin):
    add_form = SCUserCreationForm
    form = SCUserChangeForm
    model = SCUser
    list_display = ['username','first_name', 'last_name', 
                    'WriteAccess', 'ReadAccess', 'ConfigAccess']
    add_fieldsets = [
                        [None, {
                            'classes': ('wide',),
                            'fields': ['first_name', 'last_name', 'username', 'password1', 'password2', 
                            'WriteAccess', 'ReadAccess', 'ConfigAccess']
                        }]
                    ] 
    actions = ['delete_selected']
    list_filter = ()  # no filter column
    exclude = ('password',)
    fieldsets = (
                    (_('Personal info'), {'fields': ('first_name', 'last_name','Notes', 'Language')}),
                    (_('Permissions'), {'fields': ('WriteAccess', 'ReadAccess', 'ConfigAccess',
                                    'is_active', 'is_staff', 'is_superuser')}),
                )

    def delete_selected(self, request, obj):
        for o in obj.all():
            o.delete()

    delete_selected.short_description = "Effacer Usager Sélectionnés"

    def delete_model(self, request, obj):
        obj.delete()

    # delete_model.short_description = 'Delete SC User'


admin.site.register(SCUser, SCUserAdmin)
admin.site.site_header = 'uHistorian Sécurité'
admin.site.site_title = 'uHistorian Sécurité'
admin.site.index_title = 'uHistorian Sécurité'
admin.site.site_url = '/tools/'
admin.site.enable_nav_sidebar = False  # no left navigation column in the admin

