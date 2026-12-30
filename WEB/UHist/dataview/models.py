from django.db import models
from django.conf import settings
from datetime import datetime

# Create your models here.
class TagData(models.Model):

    RecID = models.AutoField(primary_key=True)
    TagID = models.IntegerField()
    TimeStamp = models.DateTimeField(default=datetime.now, blank=False)
    TimeStampUTC = models.DateTimeField(default=datetime.now, blank=False)
    Value = models.DecimalField(max_digits=5, decimal_places=2, null=True, blank=True)
    Signal = models.DecimalField(max_digits=5, decimal_places=2, null=True, blank=True)
   
    def __str__(self):
        return str(self.RecID)

    class Meta:
        verbose_name_plural = "TagDatas"
        db_table = 'TagData'

    def save(self, *args, **kwargs):
        super(TagData, self).save(*args, **kwargs)