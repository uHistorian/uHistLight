from django.db import models
from django.conf import settings
from datetime import datetime


class ConfigEmail(models.Model):

    ID = models.IntegerField(primary_key=True)
    EmailFrom =  models.TextField(max_length=50, null=True, blank=True)
    EmailTo =  models.TextField(null=True, blank=True)
    SMSTo =  models.TextField(null=True, blank=True)
    SMTPServer =  models.TextField(max_length=50, null=True, blank=True)
    SMTPPort = models.IntegerField( null=True, blank=True)
    SMTPUser =  models.TextField(max_length=50, null=True, blank=True)
    SMTPPassword =  models.TextField(max_length=100, null=True, blank=True)
    SubjectPrefix =  models.TextField(max_length=15, null=True, blank=True)
    EmailSubject =  models.TextField(max_length=400, null=True, blank=True)
    EmailMessage =  models.TextField(max_length=400, null=True, blank=True)
    SMSTopic =  models.TextField(max_length=140, null=True, blank=True)
    WatchDogFrequency = models.IntegerField( null=True, blank=True)
    WatchDogModule = models.BooleanField(null=True, default=0)
    WatchDogTag = models.BooleanField(null=True, default=0)
    UpdatedBy  =  models.TextField(max_length=50, null=True, blank=True)
    UpdatedDT = models.DateTimeField(default=datetime.now, null=True, blank=True)

    def __str__(self):
        return str(self.Description)

    class Meta:
        verbose_name_plural = "ConfigEmails"
        db_table = 'ConfigEmail'

    def save(self, *args, **kwargs):
        super(ConfigEmail, self).save(*args, **kwargs)  
        print('save parameters model')

class Contact(models.Model):
    ContactID = models.AutoField(primary_key=True)
    ContactName =  models.TextField(max_length=50, null=True, blank=True)
    ContactEmail =  models.TextField(max_length=50, null=True, blank=True)
    ContactSMS =  models.TextField(max_length=50, null=True, blank=True)
    SendErrorMail = models.BooleanField(null=True, default=0)
    SMSProvider =  models.TextField(max_length=50, null=True, blank=True)
    UpdatedBy  =  models.TextField(max_length=50, null=True, blank=True)
    UpdatedDT = models.DateTimeField(default=datetime.now, null=True, blank=True)        
    
    def __str__(self):
        return str(self.ContactName)

    class Meta:
        verbose_name_plural = "Contacts"
        db_table = 'Contact'

    def save(self, *args, **kwargs):
        super(Contact, self).save(*args, **kwargs)  
        print('save Contact model')


class ContactSMSProvider(models.Model):
    ProviderID = models.AutoField(primary_key=True)
    ProviderName =  models.TextField(max_length=50, null=True, blank=True)
    EmailExtension =  models.TextField(max_length=50, null=True, blank=True)

    def __str__(self):
        return str(self.ProviderName)

    class Meta:
        verbose_name_plural = "ContactSMSProviders"
        db_table = 'ContactSMSProvider'


class ConfigMain(models.Model):

    ID = models.IntegerField(primary_key=True)
    ClientName =  models.TextField(max_length=50, null=True, blank=True)
    ContactName =  models.TextField(max_length=50, null=True, blank=True)
    ContactPhone =  models.TextField(max_length=10, null=True, blank=True)
    ContactEmail =  models.TextField(max_length=50, null=True, blank=True)
    MaxTag = models.IntegerField( null=True, blank=True, default=100)
    MaxModule = models.IntegerField( null=True, blank=True, default=10)
    ClientTagPrefix =  models.TextField(max_length=5, null=True, blank=True)
    ReleaseDate = models.DateTimeField(null=True, blank=True)
    ReleaseVersion = models.TextField(max_length=50, null=True, blank=True)
    Longitude =  models.DecimalField(max_digits=20, decimal_places=15, null=True, blank=True)
    Latitude =  models.DecimalField(max_digits=20, decimal_places=15, null=True, blank=True)
    OpenWeatherAPIKey =  models.TextField(max_length=50, null=True, blank=True)
    UpdatedBy  =  models.TextField(max_length=50, null=True, blank=True)
    UpdatedDT = models.DateTimeField(default=datetime.now, null=True, blank=True)
   

    def __str__(self):
        return str(self.ClientName)

    class Meta:
        verbose_name_plural = "ConfigMain"
        db_table = 'ConfigMain'

    def save(self, *args, **kwargs):
        try:
            super(ConfigMain, self).save(*args, **kwargs)  
            print('save ConfigMain model')
        except:
            raise('cannot be saved.')
            
class ConfigDigital(models.Model):

    # not an identity column in the database: the view computes the next number
    DigitalSetID = models.IntegerField(primary_key=True)
    DigitalSetName =  models.TextField(max_length=50, null=False, blank=False)
    Protected = models.BooleanField( null=True, default=0)

    def __str__(self):
        return str(self.DigitalSetName)

    class Meta:
        verbose_name_plural = "ConfigDigitals"
        db_table = 'DigitalSet'


class ConfigDigitalState(models.Model):

    # DjangoKey is an identity column: AutoField lets SQL Server assign it
    DjangoKey =  models.AutoField(primary_key=True)
    DigitalSetID = models.ForeignKey(ConfigDigital, on_delete=models.DO_NOTHING,db_column='DigitalSetID')
    DigitalSetStateID = models.IntegerField(null=True, blank=True)
    DigitalSetStateName =  models.TextField(max_length=50, null=False, blank=False)

    def __str__(self):
        return str(self.DigitalSetStateName)

    class Meta:
        verbose_name_plural = "DigitalSetStates"
        db_table = 'DigitalSetState'
        managed = False
        unique_together = (("DigitalSetID", "DigitalSetStateID"))


# ----------------------------------------------------------------------------
# Interfaces: a data source type (DataSource, e.g. MQTT) has instances
# (DataSourceInstance). Each instance keeps its own settings as JSON in Config
# and runs as one systemd unit (ServiceName). The tables are created by SQL
# scripts: managed = False, Django never creates nor alters them.
# ----------------------------------------------------------------------------

class DataSource(models.Model):
    DataSourceID = models.IntegerField(primary_key=True)
    DataSourceName = models.CharField(max_length=20)

    def __str__(self):
        return str(self.DataSourceName)

    class Meta:
        db_table = 'DataSource'
        managed = False


class DataSourceInstance(models.Model):
    InstanceID = models.AutoField(primary_key=True)
    DataSourceID = models.ForeignKey(DataSource, on_delete=models.DO_NOTHING, db_column='DataSourceID')
    InstanceName = models.CharField(max_length=100)
    Active = models.IntegerField(default=0)
    ServiceName = models.CharField(max_length=100, null=True, blank=True)
    Config = models.TextField(null=True, blank=True)

    def __str__(self):
        return str(self.InstanceName)

    class Meta:
        db_table = 'DataSourceInstance'
        managed = False
