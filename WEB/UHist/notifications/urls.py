from django.urls import path

from notifications import views as notifications_views

urlpatterns = [
    path('',notifications_views.notifications, name='index'),
    path('list/',notifications_views.notifications, name='notifications'),
    path('tree_data/',notifications_views.tree_data, name='notification_tree'),
    path('notification/<int:pk>/updatecontent/',notifications_views.NotificationUpdateContent.as_view(), name='notification_editcontent'),
    path('notification/<int:pk>/delete/',notifications_views.NotificationDelete.as_view(), name='notification_delete'),
    path('notification/new/',notifications_views.NotificationCreate.as_view(), name='notification_new_display'),  
    path('notification/new/',notifications_views.NotificationCreate.as_view(), name='notification_new'), 
    path('condition/<int:pk>/updatecontent/',notifications_views.ConditionUpdateContent.as_view(), name='condition_editcontent'),
    path('condition/new/<int:id>',notifications_views.add_condition, name='contion_new'), 
    path('condition/<int:pk>/delete/',notifications_views.ConditionDelete.as_view(), name='condition_delete'),
    path('contact/list/<int:id>',notifications_views.contact_table, name='contact_table'), 
    path('contact/remove/<int:notifid>/<int:contactid>',notifications_views.remove_contact, name='remove_contact'), 
    path('contact/add/<int:notifid>/<int:contactid>',notifications_views.add_contact, name='add_contact'), 
]