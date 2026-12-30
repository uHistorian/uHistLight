from django.db import models
from django.conf import settings
from datetime import datetime


class MessageLog(models.Model):

    MessageID = models.IntegerField(primary_key=True)
    TimeStamp = models.DateTimeField(default=datetime.now, null=True, blank=True)
    MessageLog =  models.TextField(null=True, blank=True)
    MessageCode = models.IntegerField( null=True, blank=True)
    AppName =  models.TextField(max_length=50, null=True, blank=True)

    def __str__(self):
        return str(self.MessageID)

    class Meta:
        verbose_name_plural = "MessageLogs"
        db_table = 'MessageLog'

    def save(self, *args, **kwargs):
        super(MessageLog, self).save(*args, **kwargs)   