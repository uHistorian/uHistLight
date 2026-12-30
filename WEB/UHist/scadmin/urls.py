
import os
from django.contrib.auth.decorators import login_required, permission_required
from django.contrib.auth import views as auth_views
from django.contrib import admin
from django.urls import path
from scadmin import views as ipsettingsviews


urlpatterns = [
    path('login/', auth_views.LoginView.as_view(template_name="registration/login.html"), name='login'),
    path('logout/', auth_views.LogoutView.as_view(), name='logout'),
    path('language/', ipsettingsviews.set_language, name='set_language'),
    path('password/', ipsettingsviews.call_passwordform, name='changepasswordform'),
    path('password_change/', ipsettingsviews.change_password, name='changepassword'),
    ]


    