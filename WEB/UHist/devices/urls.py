"""URL configuration of the devices application."""

from django.urls import path

from devices import views as device_views

urlpatterns = [
    path('', device_views.devices, name='devices'),
    path('list/', device_views.devices, name='devices'),
    path('item/', device_views.devices, name='item'),
    path('item/<int:pk>/', device_views.device_detail, name='device_item'),
    path('item/<int:pk>/updatecontent/', device_views.DeviceUpdateContent.as_view(), name='device_editcontent'),
    path('new/', device_views.DeviceCreate.as_view(), name='device_new'),
    path('<int:pk>/delete/', device_views.DeviceDelete.as_view(), name='device_delete'),
    path('sensor/<int:deviceid>/<int:sensorid>/updatecontent/', device_views.SensorUpdateContent.as_view(), name='sensor_editcontent'),
    path('sensor/', device_views.devices, name='sensors'),
    path('sensor/<int:pk>/<int:sensorid>/', device_views.sensor_detail, name='sensor_item'),
    path('device_data/', device_views.device_data, name='data'),
    path('sensor/<int:pk>/delete/', device_views.SensorDelete.as_view(), name='sensor_delete'),
    path('sensor/<int:id>/new/', device_views.add_sensor, name='sensor_new'),
]
