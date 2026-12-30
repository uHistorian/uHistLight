from django.urls import path

from taggroups import views as taggroup_views

urlpatterns = [
    path('',taggroup_views.index, name='groups'),
    path('group/',taggroup_views.index, name='group_afterupdate'),
    path('group/<int:groupid>',taggroup_views.group_info, name='group'),
    path('group/<int:pk>/updatecontent/',taggroup_views.TagGroupUpdateContent.as_view(), name='group_editcontent'),
    path('new/', taggroup_views.TagGroupCreate.as_view(), name='group_new'),
    path('<int:pk>/delete/',taggroup_views.TagGroupDelete.as_view(), name='group_delete'),
    path('data/', taggroup_views.GroupListJson.as_view(), name='group_list_json'),
    path('details/<int:id>', taggroup_views.group_detail, name='group_details'),
    path('group/updatedata/', taggroup_views.group_taglistupdate, name='group_tag_update'),
    path('tree_data/', taggroup_views.tree_data, name='tree_groupdata'),
]