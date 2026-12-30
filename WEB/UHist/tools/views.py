import os
from django.shortcuts import render
from django.db import connection
from django.http import JsonResponse
from tools import tools
from django.utils.translation import gettext as _

from django.db import connection
import json

# Create your views here.
def menu(request):

    if not request.user.is_authenticated:
        return render(request, 'registration/logged_out.html')
        
    if request.user.ConfigAccess == 0:
        return render(request, 'registration/logged_out.html')

    context = {
            'title': ''
    }

    return render(request, 'tools/main_menu.html', context) 

def splashScreen(request):

    with connection.cursor() as cursor:
        cursor.execute("""
                        select ReleaseVersion, ReleaseDate,
                                ClientName, ContactName, 
                                ContactPhone, 
                                MaxTag, MaxModule, ContactEmail
                        from ConfigMain

                        """)  
        row = cursor.fetchone()

    context = {
        'title': _('uHistorian Web'),
        'version': row[0],
        'dateParution': row[1],
        'contactName': row[3],
        'clientName': row[2],
        'contactPhone': row[4],
        'maxTags': row[5],
        'maxModules': row[6],
        'contactEmail': row[7]
    }

    return render(request, 'tools/splash_screen.html', context)

# def notYetDone(request):


    # context = {
        # 'title': _('En construction....'),
    # }
    # return render(request, 'tools/notyetdone.html', context)

def menuOptions(request):

    if not request.user.is_authenticated:
        return render(request, 'registration/logged_out.html')    
    context = {
        'title': '' 
    }    
    return render(request, 'tools/menu_options.html', context)

def uhist(request):

    if not request.user.is_authenticated:
        return render(request, 'registration/logged_out.html')

    context = {
        'title': ''
    }

    return render(request, 'tools/menu_uhist.html', context) 

def menuApps(request):

    if not request.user.is_authenticated:
        return render(request, 'registration/logged_out.html') 

    hasConfig = ' ok ' if request.user.ConfigAccess == 1 else None  

    context = {
            'configRight': hasConfig,
    }

    return render(request, 'tools/menu_apps.html', context)

def get_errorcontext(strMsg):
    context = {
                'result': 'error',
                'error': 1,
                'errormessage':strMsg
            }
    return context
