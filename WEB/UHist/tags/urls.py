from django.urls import path

from tags import views as tags_views

urlpatterns = [
    path('',tags_views.index, name='tags'),
    path('tag/',tags_views.index, name='tag_afterupdate'),
    path('tag/<int:tagid>',tags_views.tag_detail, name='tag'),
    path('tag/<int:pk>/updatecontent/',tags_views.TagUpdateContent.as_view(), name='tag_editcontent'),
    path('new/', tags_views.TagCreate.as_view(), name='tag_new'),
    path('<int:pk>/delete/',tags_views.TagDelete.as_view(), name='tag_delete'),
    path('data/', tags_views.TagListJson.as_view(), name='tag_list_json'),
    path('equation/test/', tags_views.test_equation, name='test_equation'),
    path('equation/testsignal/', tags_views.test_calcsignal, name='test_signalequation'),
    path('equation/editor/', tags_views.editor_display, name='editor_display'),
    path('totalizer/value/', tags_views.totalizer_updatevalue, name='totalizer_updatevalue'),
]