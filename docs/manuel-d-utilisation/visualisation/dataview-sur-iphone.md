# Dataview sur iPhone

Dataview sur iPhone permet de consulter vos groupes de tags, leurs valeurs actuelles et leur historique sur 2, 8, 24 ou 72 heures, un tag à la fois. L'application fonctionne partout où le téléphone peut joindre le serveur uHistorian : réseau local ou VPN.

!!! info

    Les captures d'écran de cette page proviennent d'une version antérieure de l'application.

## Avant de commencer : le certificat

L'application communique avec uHistorian en **HTTPS** (port 443). Le serveur utilise un certificat auto-signé, qu'il faut installer une fois sur chaque iPhone.

1.  Demander à l'administrateur le fichier `uhistorian.crt` (sur le serveur : `/etc/ssl/uhistorian/uhistorian.crt`) ;
2.  Le copier sur l'iPhone (AirDrop, courriel ou Fichiers) et installer le profil ;
3.  L'activer dans **Réglages > Général > Informations > Réglages de confiance du certificat**.

L'adresse entrée dans l'application doit être un nom ou une adresse IP inscrits dans le certificat.

!!! warning

    Si l'adresse IP du serveur change, le certificat ne correspond plus. L'administrateur doit en générer un nouveau, puis il faut l'installer de nouveau sur chaque iPhone.

## Se connecter

Capture à venir : écran de connexion.

1.  Entrer l'adresse du serveur uHistorian ;
2.  Entrer votre nom d'utilisateur et votre mot de passe : ce sont ceux du site web ;
3.  Toucher le bouton de connexion. En cas d'erreur, lire le message, vérifier l'adresse et le certificat, puis recommencer.

!!! info

    La session est valide pendant 8 heures.

## Navigation

1.  L'application s'ouvre sur la liste des [groupes de tags](../configuration/groupes-de-tags.md) ;

    ![Groupes de tags](../../assets/dataview-sur-iphone/image2018-5-30-19-56-14.webp){ width=250 }

2.  Choisir un groupe : ses tags apparaissent dans la liste du bas, avec leur nom, leur valeur actuelle et l'horodate de la dernière lecture ;

    ![Tags du groupe](../../assets/dataview-sur-iphone/image-20220526-192430.png){ width=252 }

3.  Toucher un tag, puis le bouton **Graphique** :

    ![Bouton Graphique](../../assets/dataview-sur-iphone/2018-05-30-20-01-22.webp){ width=250 }

4.  L'écran du graphique montre : (1) le nom du tag, (2) la valeur actuelle, (3) l'indicateur de [limites](../configuration/tags.md), (4) la courbe, (5) le choix de la période et (6) le bouton de rafraîchissement ;

    ![Graphique](../../assets/dataview-sur-iphone/image2018-5-30-20-17-51.webp){ width=250 }

5.  Revenir à l'écran principal avec la flèche en haut à gauche ;

6.  Le bouton **Propriétés** montre la configuration du tag sélectionné :

    ![Bouton Propriétés](../../assets/dataview-sur-iphone/2018-05-30-20-23-23.webp){ width=250 }

    ![Détails du tag](../../assets/dataview-sur-iphone/image2018-5-30-20-24-49.webp){ width=250 }

7.  Le bouton de sortie ferme la session :

    ![Bouton de sortie](../../assets/dataview-sur-iphone/2018-05-30-20-28-08.webp){ width=250 }
