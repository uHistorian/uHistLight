from django.db import models
from django.conf import settings
from django.contrib.auth.models import AbstractUser, BaseUserManager
from django.utils import timezone

from django.db import connection

class SCUserManager(BaseUserManager):
    def create_user(self, username, password):
        if not username:
            raise ValueError("I KNOW YOU HAVE A NAME")
        if not password:
            raise ValueError("PASSWORD?!?!?!? HELLO??")
        # if not alias:
        #     alias = username
        
        # user = self.model(
        #      username = username,
        #      alias = alias)
        user = self.model(username = username)
        user.set_password(password)
        user.save()

        return user

    def create_superuser(self, username, password, email=None):
        user = self.create_user(username, password)
        user.is_staff = True
        user.is_superuser = True
        user.save()

        return user     

class SCUser(AbstractUser):
    objects = SCUserManager()

    Notes =  models.TextField(max_length=100,null=True, blank=True)
    ReadAccess = models.BooleanField(default=True)
    WriteAccess = models.BooleanField(default=True)
    ConfigAccess = models.BooleanField(default=True)
    MaestrEauAccess = models.BooleanField(default=False)
    # Interface language chosen by the user (see settings.LANGUAGES); column Language of scadmin_scuser
    Language = models.CharField(max_length=10, default=settings.LANGUAGE_CODE, choices=settings.LANGUAGES)
    
    USERNAME_FIELD = 'username'
    #REQUIRED_FIELDS = ['first_name', 'last_name']




    def __str__(self):
        return self.username

    def has_perm(self, perm, obj=None):
        # Simplest possible answer: Yes, always
        return True

    def has_module_perms(self, app_label):
        # Simplest possible answer: Yes, always
        return True

    def ChangePassword(self, password):
        pass

    # def set_password(self, raw_password):
    #     print('raw password = ' + raw_password)
    #     usr = self.username
    #     print(usr)

    #     print('******** change db password *****')
    #     with connection.cursor() as cursor:
    #         cursor.execute("""
    #                         Exec sc_ChangePassword %s, %s                             
    #                     """, [usr, raw_password])         
        
    #     # self.password = super(AbstractUser,self).set_password(raw_password)

    #     pass

    # def save(self):
    #     print("**** saving Django User model ***** "