# Notifications et gestion des événements

Une notification nous avertit quand la valeur d'un ou de plusieurs tags (mesurés, calculés ou externes) répond à des conditions : par exemple, une serre qui dépasse 30 °C ou un réservoir presque vide.

Chaque déclenchement crée un **événement**, consultable avec [Event Viewer](../visualisation/eventview.md). On peut aussi créer une notification sans destinataire, pour seulement enregistrer des événements.

![Notification et ses contacts](../../assets/notifications-et-gestion-des-evenements/notification.png){ width=900 }

Les alertes peuvent être envoyées par **courriel**, par **Telegram** et par **Pushover** (notification sur le téléphone).

## Préparer les envois

1.  Configurer le serveur de courriel : [Paramètres](parametres-generaux.md), section **Email** ;
2.  Créer les destinataires : section **Contacts** ;
3.  Pour Telegram ou Pushover, enregistrer le jeton sur le serveur (voir [Telegram et Pushover](parametres-generaux.md#telegram-et-pushover)).

## Ajouter une notification

1.  Cliquer sur le bouton **+** au bas de la liste ;
2.  Entrer le nom et sauvegarder (disquette) ;
3.  Remplir les paramètres, puis **toujours sauvegarder**.

| Champ | Description |
|---|---|
| Nom, Description | Identification de la notification |
| Priorité | URGENT, MODERATE ou LOW ; détermine l'insistance de l'alerte sur le téléphone |
| Active | La notification n'est surveillée que si la case est cochée |
| Fréquence, Unité | Intervalle entre les vérifications (secondes, minutes, heures ou jours) |
| Ré envois | Renvoyer l'alerte à chaque vérification tant que les conditions sont remplies |
| Délai | Attente en secondes avant de déclencher : les conditions sont vérifiées de nouveau à la fin du délai |
| Object | Sujet du courriel et titre de l'alerte |
| Message | Texte du courriel |
| SMS Topic | Texte de l'alerte envoyée sur le téléphone |
| Exéc. au début, Exéc. à la fin | Fonction Python de `BIN/Lib/NotifLib.py` exécutée au début et à la fin de l'événement |
| Type événement | Classe l'événement pour la recherche |
| Autre ID | Identifiant libre (ex. : numéro d'équipement) reporté sur l'événement |
| Notes | Notes libres |

Quand les conditions cessent d'être remplies, l'événement est fermé et un message de retour à la normale est envoyé aux destinataires.

## Ajouter des destinataires

1.  Choisir un contact dans la **Liste des contacts** ;
2.  Cliquer sur le bouton **+** à côté de la liste ;
3.  Répéter au besoin. La poubelle sur une ligne retire le destinataire.

## Ajouter des conditions

1.  Cliquer sur le bouton **+** à droite du nom de la notification, dans la liste ;

2.  Une condition est créée sous la notification :

    ![Condition](../../assets/notifications-et-gestion-des-evenements/condition.png){ width=900 }

3.  Entrer :

    - le nom de la condition ;
    - le **Tag** surveillé ;
    - l'opérateur de comparaison : `>=`, `<=`, `>`, `<`, `!=` ou `==` ;
    - la valeur ;
    - l'**Opérateur suivant**, pour chaîner la condition suivante : `AND` (les deux doivent être vraies) ou `OR` (l'une ou l'autre) ;
    - une note, au besoin ;

4.  Sauvegarder la condition.

!!! warning

    La **dernière** condition doit avoir un opérateur suivant **vide**. Évitez de mettre trop de conditions dans une notification : créez-en plutôt une autre.

## Activer la notification

Cocher **Active** et sauvegarder. La cloche de la notification devient verte dans la liste.

## Modifier ou effacer

- Choisir la notification ou la condition, faire les changements et sauvegarder ;
- pour retirer une condition ou une notification, cliquer sur la poubelle de son panneau et confirmer.

## Priorité des alertes sur le téléphone

| Priorité | Pushover | Telegram |
|---|---|---|
| URGENT | Urgence : répétée jusqu'à ce qu'on en accuse réception | Avec son |
| MODERATE | Élevée, une fois | Avec son |
| LOW | Normale | Silencieuse |

Les messages de retour à la normale sont envoyés en priorité normale (Pushover) et sans son (Telegram).
