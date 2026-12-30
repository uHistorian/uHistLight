from django.urls import path

from parameters import views as parameters_views

urlpatterns = [
    path('',parameters_views.index, name='parameters'),
    # contacts (JSON API used by contact_config.html)
    path('contacts/', parameters_views.contact_list, name='contact_list'),
    path('contacts/save/', parameters_views.contact_save, name='contact_save'),
    path('contacts/<int:pk>/delete/', parameters_views.contact_delete, name='contact_delete'),
    path('types/',parameters_views.parameter_types, name='parameter_types'),
    path('type/<int:pk>/',parameters_views.parameter_type, name='parameter_type'),
    path('parameter/updateemailcontent/',parameters_views.EmailUpdateContent.as_view(), name='email_editcontent'),
    path('parameter/updatewatchdogcontent/',parameters_views.WatchDogUpdateContent.as_view(), name='watchdog_editcontent'),
    path('parameter/updatesitecontent/',parameters_views.SiteUpdateContent.as_view(), name='site_editcontent'),
    # digital sets (JSON API used by digital_config.html)
    path('digitalsets/', parameters_views.digitalset_list, name='digitalset_list'),
    path('digitalsets/<int:pk>/', parameters_views.digitalset_detail, name='digitalset_detail'),
    path('digitalsets/save/', parameters_views.digitalset_save, name='digitalset_save'),
    path('digitalsets/<int:pk>/delete/', parameters_views.digitalset_delete, name='digitalset_delete'),
    # interface instances (JSON API used by interface_mqtt_config.html); kind = 'mqtt'
    path('interfaces/<slug:kind>/', parameters_views.interface_list, name='interface_list'),
    path('interfaces/<slug:kind>/save/', parameters_views.interface_save, name='interface_save'),
    path('interfaces/<slug:kind>/<int:pk>/', parameters_views.interface_detail, name='interface_detail'),
    path('interfaces/<slug:kind>/<int:pk>/delete/', parameters_views.interface_delete, name='interface_delete'),
    path('interfaces/<slug:kind>/<int:pk>/<slug:action>/', parameters_views.interface_service, name='interface_service'),
    # uHistorian services (JSON API used by services_config.html)
    path('services/', parameters_views.services_list, name='services_list'),
    path('services/<slug:name>/<slug:action>/', parameters_views.service_action, name='service_action'),
]
