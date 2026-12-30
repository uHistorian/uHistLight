from django.db import models
from django.conf import settings
from datetime import datetime
from django.utils.translation import gettext_lazy as _

BOOL_CHOICES = ((True, _('On')), (False, _('Off')))

# Create your models here.

# max_length = size of the SQL columns of Tags / vwTagsList (uhist-srv01, 2026-12-01, #107):
# a longer limit than the column fails in SQL, a shorter one refuses valid tags (MQTT descriptions).
class Tags(models.Model):

    TagID = models.IntegerField(primary_key=True)
    TagName =  models.TextField(max_length=50)
    Description =  models.TextField(max_length=100,null=True, blank=True)
    DescriptionShort =  models.TextField(max_length=15,null=True, blank=True)    
    EngUnit =  models.TextField(max_length=15,null=True, blank=True)
    SignalEngUnit = models.TextField(max_length=15,null=True, blank=True)
    DataType = models.TextField(max_length=10, default='FLOAT32',null=True, blank=True)
    DigitalSetID = models.IntegerField(default=0,null=True, blank=True)
    StepChange = models.BooleanField(choices=BOOL_CHOICES, default=False)
    PushPull = models.BooleanField(choices=BOOL_CHOICES, default=False)
    # link to the sensor (DeviceSensor.SensorID); Tags.SensorName was dropped
    SensorID = models.IntegerField(null=True, blank=True)
    DataSource = models.IntegerField(null=True, blank=True)
    Equation =  models.TextField(max_length=500, null=True, blank=True)
    SignalToValueEq =  models.TextField(max_length=500,null=True, blank=True)
    Zero =  models.DecimalField(max_digits=10, decimal_places=5, null=True, blank=True)
    Span =  models.DecimalField(max_digits=10, decimal_places=5, null=True, blank=True)
    Typical =  models.DecimalField(max_digits=10, decimal_places=5, null=True, blank=True)
    DisplayDigits = models.IntegerField(default=1,null=True, blank=True)
    LowLowLimit =  models.DecimalField(max_digits=10, decimal_places=5, null=True, blank=True)
    LowLimit =  models.DecimalField(max_digits=10, decimal_places=5, null=True, blank=True)
    HighLimit =  models.DecimalField(max_digits=10, decimal_places=5, null=True, blank=True)
    HighHighLimit =  models.DecimalField(max_digits=10, decimal_places=5, null=True, blank=True)
    Notes =  models.TextField(max_length=100,null=True, blank=True)
    ArchiveRate = models.IntegerField(default=30,null=True, blank=True)
    ScanState = models.BooleanField(choices=BOOL_CHOICES, default=True)
    Status = models.IntegerField(default=0)
    UpdatedBy =  models.TextField(max_length=50)
    UpdatedDT = models.DateTimeField(default=datetime.now, blank=False)
    TotalizerType = models.IntegerField(default=0, null=True, blank=True)
    TotalSourceTagID = models.IntegerField(default=0, null=True, blank=True)
    TotalTimeUnit = models.IntegerField(default=0, null=True, blank=True)
    InstrumentTag =  models.TextField(max_length=100, null=True, blank=True)
    TotalStartDate = models.DateTimeField(null=True, blank=True)
    DeadBand =  models.DecimalField(max_digits=4, decimal_places=1, default=0, null=False, blank=True)
    DeadBandPct =  models.DecimalField(max_digits=4, decimal_places=1,default=0,  null=False, blank=True)
    DeadBandPctSwitch = models.BooleanField(choices=BOOL_CHOICES, default=False)
    ExceptionVal =  models.DecimalField(max_digits=4, decimal_places=1, default=0, null=False, blank=True)
    ExceptionPct =  models.DecimalField(max_digits=4, decimal_places=1, default=0, null=False, blank=True)
    ExceptionPctSwitch = models.BooleanField(choices=BOOL_CHOICES, default=False) 
    
    def __str__(self):
        return str(self.TagName)

    class Meta:
        verbose_name_plural = "Tags"
        db_table = 'Tags'
        managed = False

    def save(self, *args, **kwargs):
        # print("start date: " + str(self.TotalStartDate))
        super(Tags, self).save(*args, **kwargs)

class TagsCreate(models.Model):

    TagID = models.AutoField(primary_key=True)
    TagName =  models.TextField(max_length=50)
    Description =  models.TextField(max_length=100,null=True, blank=True)
    DescriptionShort =  models.TextField(max_length=15,null=True, blank=True)    
    EngUnit =  models.TextField(max_length=15,null=True, blank=True)
    SignalEngUnit = models.TextField(max_length=15,null=True, blank=True)
    DataType = models.TextField(max_length=10, default='FLOAT32',null=True, blank=True)
    DigitalSetID = models.IntegerField(default=0,null=True, blank=True)
    StepChange = models.BooleanField(choices=BOOL_CHOICES, default=False)
    PushPull = models.BooleanField(choices=BOOL_CHOICES, default=False)
    # link to the sensor (DeviceSensor.SensorID); Tags.SensorName was dropped
    SensorID = models.IntegerField(null=True, blank=True)
    DataSource = models.IntegerField(null=True, blank=True)
    Equation =  models.TextField(max_length=500, null=True, blank=True)
    SignalToValueEq =  models.TextField(max_length=500,null=True, blank=True)
    Zero =  models.DecimalField(max_digits=10, decimal_places=5, null=True, blank=True)
    Span =  models.DecimalField(max_digits=10, decimal_places=5, null=True, blank=True)
    Typical =  models.DecimalField(max_digits=10, decimal_places=5, null=True, blank=True)
    DisplayDigits = models.IntegerField(default=1,null=True, blank=True)
    LowLowLimit =  models.DecimalField(max_digits=10, decimal_places=5, null=True, blank=True)
    LowLimit =  models.DecimalField(max_digits=10, decimal_places=5, null=True, blank=True)
    HighLimit =  models.DecimalField(max_digits=10, decimal_places=5, null=True, blank=True)
    HighHighLimit =  models.DecimalField(max_digits=10, decimal_places=5, null=True, blank=True)
    Notes =  models.TextField(max_length=100,null=True, blank=True)
    ArchiveRate = models.IntegerField(default=30,null=True, blank=True)
    ScanState = models.BooleanField(choices=BOOL_CHOICES, default=True)
    Status = models.IntegerField(default=0)
    UpdatedBy =  models.TextField(max_length=50)
    UpdatedDT = models.DateTimeField(default=datetime.now, blank=False)
    TotalizerType = models.IntegerField(default=0, null=True, blank=True)
    TotalSourceTagID = models.IntegerField(default=0, null=True, blank=True)
    TotalTimeUnit = models.IntegerField(default=0, null=True, blank=True)
    InstrumentTag =  models.TextField(max_length=100, null=True, blank=True)
    TotalStartDate = models.DateTimeField(null=True, blank=True)
    DeadBand =  models.DecimalField(max_digits=4, decimal_places=1, default=0, null=False, blank=True)
    DeadBandPct =  models.DecimalField(max_digits=4, decimal_places=1,default=0,  null=False, blank=True)
    DeadBandPctSwitch = models.BooleanField(choices=BOOL_CHOICES, default=False)
    ExceptionVal =  models.DecimalField(max_digits=4, decimal_places=1, default=0, null=False, blank=True)
    ExceptionPct =  models.DecimalField(max_digits=4, decimal_places=1, default=0, null=False, blank=True)
    ExceptionPctSwitch = models.BooleanField(choices=BOOL_CHOICES, default=False)
    
    def __str__(self):
        return str(self.TagName)

    class Meta:
        verbose_name_plural = "Tags"
        db_table = 'Tags'

    def save(self, *args, **kwargs):
        # print("start date: " + str(self.TotalStartDate))
        super(TagsCreate, self).save(*args, **kwargs)

class TagsList(models.Model):

    TagID = models.AutoField(primary_key=True)
    TagName =  models.TextField(max_length=50)
    Description =  models.TextField(max_length=100,null=True, blank=True)
    DescriptionShort =  models.TextField(max_length=15,null=True, blank=True)        
    EngUnit =  models.TextField(max_length=15,null=True, blank=True)
    SignalEngUnit = models.TextField(max_length=15,null=True, blank=True)
    DataType = models.TextField(max_length=10, default='FLOAT32',null=True, blank=True)
    DigitalSetID = models.IntegerField(default=0,null=True, blank=True)
    StepChange = models.BooleanField(choices=BOOL_CHOICES, default=False)
    PushPull = models.BooleanField(choices=BOOL_CHOICES, default=False)
    # read only: name of the sensor, from DeviceSensor (vwTagsList)
    SensorName =  models.TextField(max_length=50, null=True, blank=True)
    SensorID = models.IntegerField(null=True, blank=True)
    DataSource = models.IntegerField(null=True, blank=True)
    DataSourceName = models.TextField(max_length=20, null=True, blank=True)
    Equation =  models.TextField(max_length=500, null=True, blank=True)
    SignalToValueEq =  models.TextField(max_length=500,null=True, blank=True)
    Zero =  models.DecimalField(max_digits=10, decimal_places=5, null=True, blank=True)
    Span =  models.DecimalField(max_digits=10, decimal_places=5, null=True, blank=True)
    Typical =  models.DecimalField(max_digits=10, decimal_places=5, null=True, blank=True)
    DisplayDigits = models.IntegerField(default=1,null=True, blank=True)
    LowLowLimit =  models.DecimalField(max_digits=10, decimal_places=5, null=True, blank=True)
    LowLimit =  models.DecimalField(max_digits=10, decimal_places=5, null=True, blank=True)
    HighLimit =  models.DecimalField(max_digits=10, decimal_places=5, null=True, blank=True)
    HighHighLimit =  models.DecimalField(max_digits=10, decimal_places=5, null=True, blank=True)
    Notes =  models.TextField(max_length=100,null=True, blank=True)
    ArchiveRate = models.IntegerField(default=30,null=True, blank=True)
    ScanState = models.BooleanField(choices=BOOL_CHOICES, default=True)
    Status = models.IntegerField(default=0)
    UpdatedBy =  models.TextField(max_length=50)
    UpdatedDT = models.DateTimeField(default=datetime.now, blank=False)
    TotalizerType = models.IntegerField(default=0, null=True, blank=True)
    TotalSourceTagID = models.IntegerField(default=0, null=True, blank=True)
    TotalTimeUnit = models.IntegerField(default=0, null=True, blank=True)
    InstrumentTag =  models.TextField(max_length=100, null=True, blank=True)
    TotalStartDate = models.DateTimeField(null=True, blank=True)
    DeadBand =  models.DecimalField(max_digits=4, decimal_places=1, default=0, null=False, blank=True)
    DeadBandPct =  models.DecimalField(max_digits=4, decimal_places=1,default=0,  null=False, blank=True)
    DeadBandPctSwitch = models.BooleanField(choices=BOOL_CHOICES, default=False)
    ExceptionVal =  models.DecimalField(max_digits=4, decimal_places=1, default=0, null=False, blank=True)
    ExceptionPct =  models.DecimalField(max_digits=4, decimal_places=1, default=0, null=False, blank=True)
    ExceptionPctSwitch = models.BooleanField(choices=BOOL_CHOICES, default=False)
    
    def __str__(self):
        return str(self.TagName)

    class Meta:
        verbose_name_plural = "Tags"
        db_table = 'vwTagsList'
        managed = False

    def save(self, *args, **kwargs):
        super(TagsList, self).save(*args, **kwargs)
        
