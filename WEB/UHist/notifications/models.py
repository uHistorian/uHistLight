from django.db import models
from django.conf import settings
from datetime import datetime


class Notification(models.Model):

    NotificationID = models.AutoField(primary_key=True)
    NotificationName =  models.TextField(max_length=50, null=True, blank=True)
    Active = models.BooleanField(null=True, default=0)
    Description =  models.TextField(max_length=100, null=True, blank=True)
    Priority = models.IntegerField(default=3)
    EmailSubject =  models.TextField(max_length=100, null=True, blank=True)
    EmailMessage =  models.TextField(null=True, blank=True)
    SMSTopic =  models.TextField(max_length=50, null=True, blank=True)
    Notes =  models.TextField(max_length=250, null=True, blank=True)
    Frequency = models.IntegerField( null=True, default=0)
    FrequencyUnit =  models.TextField(max_length=10, null=True, blank=True,default='Seconds')
    Delay = models.IntegerField(null=True, default=0)
    Resend = models.BooleanField(null=True, default=0)
    NextCheck = models.DateTimeField(default=datetime.now, null=True, blank=True)
    SentOnce = models.BooleanField(null=True, default=0)
    OnRaiseExec =  models.TextField(max_length=50, null=True, blank=True)
    OnEndExec =  models.TextField(max_length=50, null=True, blank=True)
    EventCode =  models.IntegerField( null=True, blank=True)   
    OtherID = models.IntegerField( null=True, blank=True)  
    UpdatedBy  =  models.TextField(max_length=50, null=True, blank=True)
    UpdatedDT = models.DateTimeField(default=datetime.now, null=True, blank=True)

    def __str__(self):
        return str(self.NotificationName)

    class Meta:
        verbose_name_plural = "Notifications"
        db_table = 'Notification'

    def save(self, *args, **kwargs):
        super(Notification, self).save(*args, **kwargs)     

class NotificationCondition(models.Model):

    RecordID = models.IntegerField(primary_key=True)
    NotificationID = models.IntegerField()
    ConditionID = models.IntegerField()
    ConditionName =  models.TextField(max_length=50, null=True, blank=True)
    ConditionTag =  models.TextField(max_length=50, null=True, blank=True)
    TagID =  models.IntegerField(blank=True)
    ConditionOperator =  models.TextField(max_length=5, null=True, blank=True)
    ConditionValue =  models.TextField(max_length=50, null=True, blank=True)
    ChainOperator =  models.TextField(max_length=5, null=True, blank=True)
    Notes =  models.TextField(max_length=250, null=True, blank=True)
    UpdatedBy  =  models.TextField(max_length=50, null=True, blank=True)
    UpdatedDT = models.DateTimeField(default=datetime.now, null=True, blank=True)

    def __str__(self):
        return str(self.ConditionName)

    class Meta:
        verbose_name_plural = "NotificationConditions"
        db_table = 'NotificationCondition'

    def save(self, *args, **kwargs):
        super(NotificationCondition, self).save(*args, **kwargs)  

