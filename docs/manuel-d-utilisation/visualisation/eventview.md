# Event Viewer

Event Viewer permet de rechercher les événements générés par les [notifications](../configuration/notifications-et-gestion-des-evenements.md) et de les annoter.

![Event Viewer](../../assets/eventview/events.png){ width=900 }

## Rechercher des événements

À l'ouverture, la liste montre les événements des dernières 24 heures.

1.  Sur l'écran principal, cliquer sur **Events Viewer** ;
2.  Choisir le type d'événement et la période (**De**, **À**) ;
3.  Cliquer sur le bouton de recherche (loupe) ;
4.  Le bouton **X** revient au filtre d'origine ;
5.  Cocher **Auto Rafraîch.** pour mettre la liste à jour toutes les 5 secondes.

La case **Rechercher**, au-dessus du tableau, filtre la liste affichée.

| **Champ** | **Description** |
|---|---|
| ID | Numéro unique de l'événement |
| Type | Type d'événement, choisi dans la notification |
| Status | **LEVÉ** tant que les conditions sont remplies, **ABAISSÉ** ensuite |
| TimeStamp | Horodate du dernier changement fait à l'événement |
| Début | Début de l'événement |
| Fin | Fin de l'événement |
| Durée | Différence entre le début et la fin |
| Conditions | Condition qui a créé l'événement |
| NotifID | Numéro de la notification qui a créé l'événement |
| AutreID | Identifiant libre défini dans la notification (ex. : numéro d'équipement) |
| Actif | Événement actif ou inactif |

## Exporter la liste en CSV

1.  Faire la recherche voulue ;
2.  Cliquer sur le bouton d'exportation, à droite du bouton en forme d'œil.

Le fichier `uhistorian_events_<date>_<heure>.csv` est enregistré dans le dossier de téléchargement du navigateur. Il contient les colonnes du tableau et tous les événements trouvés (toutes les pages), dans l'ordre affiché ; la case **Rechercher** s'applique aussi. La fin d'un événement encore en cours est laissée vide.

!!! info

    Le séparateur est le point-virgule lorsque l'interface est en français, et la virgule en anglais.

## Modifier un événement

On peut changer le début et la fin d'un événement, ajouter un commentaire et le désactiver.

!!! info

    Désactiver un événement permet d'écarter, par exemple dans des calculs statistiques, un événement créé par erreur.

1.  Choisir un événement dans la liste et cliquer sur le bouton en forme d'œil ;

2.  Faire les changements dans la fenêtre :

    ![Détail d'un événement](../../assets/eventview/event-detail.png){ width=900 }

3.  Cliquer sur **Confirmé** pour enregistrer, ou sur **Fermer** pour annuler.
