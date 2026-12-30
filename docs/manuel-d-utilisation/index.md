# Manuel d'utilisation

Cette section contient les guides d'utilisation de uHistorian. Référez-vous aux sous-sections pour chaque fonction du logiciel :

- [Visualisation](visualisation/index.md)
- [Configuration](configuration/index.md)
- [Interfaces](interfaces/index.md)
- [Maintenance](maintenance/index.md)

On accède à uHistorian avec un navigateur web ou avec l'application Dataview sur iPhone.

## Accès à uHistorian Web

1.  Ouvrir le navigateur ;

2.  Taper l'adresse IP ou l'adresse web (URL) du serveur uHistorian : `https://` pour un Raspberry Pi, `http://` pour un serveur SQL Server ;

3.  La page de connexion apparaît. La langue, **Français** ou **English**, se choisit au-dessus du formulaire :

    ![Page de connexion](../assets/manuel-d-utilisation/login.png){ width=700 }

4.  Entrer le nom d'usager et le mot de passe, puis cliquer sur **Se connecter** ;

5.  L'écran principal apparaît :

    ![Écran principal](../assets/manuel-d-utilisation/main.png){ width=700 }

    - **Dataview** : visualiser les données ([Dataview sur Web](visualisation/dataview-sur-web.md))
    - **Events Viewer** : consulter les événements ([Event Viewer](visualisation/eventview.md))
    - **Configuration** : configurer uHistorian ([Configuration](configuration/index.md))

    En haut de l'écran : **Mot de passe** ([changer son mot de passe](maintenance/changement-de-mot-de-passe.md)), le choix de la langue et **Logout** pour se déconnecter.

!!! info

    Le bouton **Configuration** n'apparaît que si votre compte a la permission de modifier la configuration.
