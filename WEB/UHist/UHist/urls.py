"""UHist URL Configuration

The `urlpatterns` list routes URLs to views. For more information please see:
    https://docs.djangoproject.com/en/2.1/topics/http/urls/
Examples:
Function views
    1. Add an import:  from my_app import views
    2. Add a URL to urlpatterns:  path('', views.home, name='home')
Class-based views
    1. Add an import:  from other_app.views import Home
    2. Add a URL to urlpatterns:  path('', Home.as_view(), name='home')
Including another URLconf
    1. Import the include() function: from django.urls import include, path
    2. Add a URL to urlpatterns:  path('blog/', include('blog.urls'))
"""

import os
from django.contrib.auth import views as auth_views
from django.contrib import admin
from django.urls import path, include
from django.views.i18n import JavaScriptCatalog
from scadmin import views as ipsettingsviews

js_info_dict = {
    'packages': ('uhist',),
}

urlpatterns = [
    path('', auth_views.LoginView.as_view(template_name="registration/login.html"), name='home'),
    path('admin/', admin.site.urls, name='admin'),
    path('scadmin/', include('scadmin.urls')),
    path('devices/', include('devices.urls')),
    path('tags/', include('tags.urls')),
    path('tools/', include('tools.urls')),
    path('groups/', include('taggroups.urls')),
    path('notifications/', include('notifications.urls')),
    path('parameters/', include('parameters.urls')),
    path('messagelogs/', include('messagelogs.urls')),
    path('dataview/', include('dataview.urls')),
    path('eventviewer/', include('eventviewer.urls')),
    path('jsi18n/', JavaScriptCatalog.as_view(), js_info_dict),
]


