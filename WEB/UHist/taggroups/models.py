from django.db import models
from django.conf import settings
from datetime import datetime

from tags.models import Tags

BOOL_CHOICES = ((True, 'On'), (False, 'Off'))

# Create your models here.

class TagGroup(models.Model):

    GroupID = models.AutoField(primary_key=True)
    Name =  models.TextField(max_length=50)


    def __str__(self):
        return str(self.Name)

    class Meta:
        verbose_name_plural = "TagGroups"
        db_table = 'TagGroup'

    def save(self, *args, **kwargs):
        super(TagGroup, self).save(*args, **kwargs)


class TagGroupTag(models.Model):

    RecordID = models.IntegerField(primary_key=True)
    Group = models.ForeignKey(TagGroup, on_delete=models.DO_NOTHING,db_column='GroupID')
    Tag = models.ForeignKey(Tags, on_delete=models.DO_NOTHING,db_column='TagID')
    

    def __str__(self):
        return str(self.GroupID)

    class Meta:
        verbose_name_plural = "TagGroupTags"
        db_table = 'TagGroupTag'

    def save(self, *args, **kwargs):
        super(TagGroupTag, self).save(*args, **kwargs)