from django.urls import path

from messagelogs import views as messagelogs_views

urlpatterns = [
    path('',messagelogs_views.messagelogs, name='index'),
    path('',messagelogs_views.messagelogs, name='messagelogs'),
    path('data',messagelogs_views.grid_data, name='messagelog_data'),
    path('item/<int:pk>',messagelogs_views.MessageLogContent.as_view(), name='messagelog_item'),
]