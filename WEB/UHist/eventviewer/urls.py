from django.urls import path

from eventviewer import views as eventviewer_views

urlpatterns = [
    path('',eventviewer_views.eventviewer, name='eventviewer'),
    path('dataEV',eventviewer_views.grid_dataEV, name='eventviewer_data'),
    path('item/<int:pk>',eventviewer_views.EventViewerToSave.as_view(), name='eventviewer_item'),
]