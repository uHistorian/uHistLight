from django.db import models
from django.conf import settings
from datetime import datetime

# Create your models here.
class vwEventViewer(models.Model):

    EventID = models.IntegerField(primary_key=True)
    TimeStamp = models.DateTimeField(default=datetime.now, null=True, blank=True)
    EventCode =  models.IntegerField( null=True, blank=True)
    EventType = models.TextField(null=True, blank=True)
    StartTime = models.DateTimeField(null=True, blank=True)
    EndTime = models.DateTimeField(null=True, blank=True)
    Duration = models.IntegerField(null=True, blank=True)
    Status =  models.TextField(null=True, blank=True)
    NotificationID = models.IntegerField(null=True)
    OtherID = models.IntegerField(null=True)
    ConditionString = models.TextField(null=True, blank=True)
    Comments =  models.TextField(max_length=500, null=True, blank=True)
    Active = models.BooleanField(null=True, default=1)
    UpdatedBy =  models.TextField(max_length=50)
    UpdatedDT = models.DateTimeField(default=datetime.now, blank=False)
    
    def __str__(self):
        return str(self.MessageID)

    class Meta:
        verbose_name_plural = "EventViewer"
        db_table = 'vwEventViewer'

    def save(self, *args, **kwargs):
        super(vwEventViewer, self).save(*args, **kwargs)   
        
class EventViewerPopupModel(models.Model):

    EventID = models.IntegerField(primary_key=True)
    TimeStamp = models.DateTimeField(default=datetime.now, null=True, blank=True)
    StartTime = models.DateTimeField(null=True, blank=True)
    EndTime = models.DateTimeField(null=True, blank=True)
    Active = models.BooleanField(null=True, default=1)
    Comments =  models.TextField(max_length=500, null=True, blank=True)
    
    def __str__(self):
        return str(self.MessageID)

    class Meta:
        verbose_name_plural = "EventViewers"
        db_table = 'EventViewer'

    def save(self, *args, **kwargs):        
        super(EventViewerPopupModel, self).save(*args, **kwargs)   
        