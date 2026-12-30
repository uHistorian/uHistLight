# Changing your password

## Change your own password

1.  On the main screen, click **Password**;

    ![Password change](../../assets-en/changement-de-mot-de-passe/password.png){ width=700 }

2.  Enter the new password;
3.  Enter it a second time to confirm;
4.  Click **Apply**.

A message appears if the two entries differ or if the password is refused. A password must have at least 8 characters, not be entirely numeric, not be too common and not resemble your personal information.

## Reset a lost password

If a user, including the administrator, has lost their password, open a session on the server and run the following command, replacing `<name>` with the user name.

**Computer (SQL Server)**:

```bash
sudo -u www-data /UHist/WEB/venv/bin/python /UHist/WEB/UHist/manage.py changepassword <name>
```

**Raspberry Pi**:

```bash
cd <uHistorian folder>
sudo UHIST_DB_ENGINE=postgresql UHIST_DB_NAME=uhist_proto WEB/venv/bin/python WEB/UHist/manage.py changepassword <name>
```

The system asks for the new password twice.
