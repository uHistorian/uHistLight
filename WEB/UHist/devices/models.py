from django.db import models, transaction
from django.utils import timezone


class Device(models.Model):

    DeviceID = models.IntegerField(primary_key=True)
    Description = models.CharField(max_length=50)
    DeviceName = models.CharField(max_length=50)
    DeviceType = models.CharField(max_length=30, null=True, blank=True)
    DeviceManufacturer = models.CharField(max_length=100, null=True, blank=True)
    Active = models.BooleanField(default=False)
    Status = models.IntegerField(default=0)
    IPAddress = models.CharField(max_length=15, null=True, blank=True)
    MacAddress = models.CharField(max_length=17, null=True, blank=True)
    LastAlive = models.DateTimeField(null=True, blank=True)
    LastAlert = models.DateTimeField(null=True, blank=True)
    ApprovedBy = models.CharField(max_length=50, null=True, blank=True)
    ApprovedDT = models.DateTimeField(null=True, blank=True)
    UpdatedBy = models.CharField(max_length=50, null=True, blank=True)
    UpdatedDT = models.DateTimeField(default=timezone.now)

    def __str__(self):
        return str(self.DeviceID)

    class Meta:
        verbose_name_plural = "Devices"
        db_table = 'Device'
        managed = False  # the schema is maintained by the SQL scripts

    def save(self, *args, **kwargs):
        if self.DeviceID not in (None, -1):
            return super().save(*args, **kwargs)

        # DeviceID is not an IDENTITY column: assign the next value
        with transaction.atomic():
            last = Device.objects.select_for_update().order_by('-DeviceID').first()
            self.DeviceID = last.DeviceID + 1 if last else 1
            kwargs['force_insert'] = True
            super().save(*args, **kwargs)


class Sensor(models.Model):

    RecordID = models.AutoField(primary_key=True)  # IDENTITY column
    SensorID = models.IntegerField()
    DeviceID = models.ForeignKey(Device, on_delete=models.CASCADE,
                                 db_column='DeviceID', related_name='sensors')
    SensorName = models.CharField(max_length=50)
    UnitOfMeasure = models.CharField(max_length=20, null=True, blank=True)
    Description = models.CharField(max_length=50)
    SensorType = models.CharField(max_length=30, null=True, blank=True)
    Notes = models.CharField(max_length=250, null=True, blank=True)
    UpdatedBy = models.CharField(max_length=50, null=True, blank=True)
    UpdatedDT = models.DateTimeField(default=timezone.now)

    def __str__(self):
        return self.SensorName or ''

    class Meta:
        verbose_name_plural = "Sensors"
        db_table = 'DeviceSensor'
        managed = False
        unique_together = (("DeviceID", "SensorID"),)

    @classmethod
    def next_sensor_id(cls, device=None):
        # SensorID is unique for all the devices (same rule as the stored procedures)
        last = cls.objects.select_for_update().order_by('-SensorID').first()
        return last.SensorID + 1 if last else 1
