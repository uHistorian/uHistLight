from django.urls import path

from dataview import views as dataview_views

urlpatterns = [
    path('',dataview_views.dataview, name='dataview'),
    path('tree_data/',dataview_views.tree_data, name='tree_data'),
    path('tree_tagdata/<int:id>',dataview_views.tree_tagdata, name='tree_tagdata'),
    path('data/<int:dataviewid>',dataview_views.chart_data, name='chart_data'),
    path('tag_displayvalues/<int:id>/<int:colorid>',dataview_views.tag_displayvalues, name='tag_displayvalues'),
    path('save/',dataview_views.SaveDisplay, name='save_display'),
    path('delete/',dataview_views.DeleteDisplay, name='delete_display'),
    path('call_deletedisplay/<int:id>',dataview_views.call_deletedisplay, name='call_deletedisplay'),
    path('create/',dataview_views.CreateDisplay, name='create_display'),
    path('tree_dataselect/<int:dataviewid>',dataview_views.tree_dataselect, name='tree_dataselect'),
    path('csv/',dataview_views.GetCSV, name='get_csv'),
    path('export/',dataview_views.export_xlsx, name='export_xlsx'),
]