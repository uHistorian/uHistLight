"""scollect URL Configuration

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
from django.urls import path
from django.views.i18n import JavaScriptCatalog
from tools import views as tools_views

urlpatterns = [
    path('', tools_views.uhist, name='uhist'),
    path('config/', tools_views.menu, name='tools'),
    path('splash_screen/', tools_views.splashScreen, name='splash_screen'),
    path('menu_options/', tools_views.menuOptions, name='menu_options'),
    # path('notyetdone/', tools_views.notYetDone, name='notyetdone'),
    path('menu_apps/', tools_views.menuApps, name='menu_apps'),
    path('jsi18n/', JavaScriptCatalog.as_view(), name='javascript-catalog'),
    ]
    