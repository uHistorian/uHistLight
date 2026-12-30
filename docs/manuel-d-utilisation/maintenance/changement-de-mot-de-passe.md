# Changement de mot de passe

## Changer son mot de passe

1.  Sur l'écran principal, cliquer sur **Mot de passe** ;

    ![Changement de mot de passe](../../assets/changement-de-mot-de-passe/password.png){ width=700 }

2.  Entrer le nouveau mot de passe ;
3.  L'entrer une deuxième fois pour confirmer ;
4.  Cliquer sur **Appliquer**.

Un message apparaît si les deux saisies diffèrent ou si le mot de passe est refusé. Un mot de passe doit compter au moins 8 caractères, ne pas être entièrement numérique, ne pas être trop courant et ne pas ressembler à vos informations personnelles.

## Réinitialiser un mot de passe perdu

Si un utilisateur, y compris l'administrateur, a perdu son mot de passe, ouvrir une session sur le serveur et lancer la commande suivante en remplaçant `<nom>` par le nom d'utilisateur.

**Ordinateur (SQL Server)** :

```bash
sudo -u www-data /UHist/WEB/venv/bin/python /UHist/WEB/UHist/manage.py changepassword <nom>
```

**Raspberry Pi** :

```bash
cd <dossier uHistorian>
sudo UHIST_DB_ENGINE=postgresql UHIST_DB_NAME=uhist_proto WEB/venv/bin/python WEB/UHist/manage.py changepassword <nom>
```

Le système demande le nouveau mot de passe deux fois.
