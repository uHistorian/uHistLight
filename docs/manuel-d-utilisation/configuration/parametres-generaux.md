# Paramètres généraux

La page **Paramètres** regroupe les réglages du serveur uHistorian. Le menu de gauche donne accès aux sections :

| Section | Rôle |
|---|---|
| [Site](#site) | Coordonnées du client |
| [Email](#email) | Serveur de courriel |
| [WatchDog](#watchdog) | Surveillance des dispositifs et des tags |
| [Contacts](#contacts) | Destinataires des alertes |
| [Digital State](#digital-state) | Listes d'états des tags digitaux |
| [Interface Open Weather](../interfaces/openweather.md) | Données météo |
| [Interface MQTT](../interfaces/mqtt.md) | Capteurs MQTT |
| [Services uHistorian](#services-uhistorian) | État et contrôle des services |

!!! info

    Toujours cliquer sur la disquette pour enregistrer les changements.

## Site

![Site](../../assets/parametres-generaux/param-site.png){ width=900 }

Nom du client, contact, téléphone et courriel. Le **Tag préfixe** (5 caractères au maximum) identifie le site dans les noms de tags. Les nombres maximums de tags et de dispositifs sont affichés à titre d'information.

## Email

![Courriel](../../assets/parametres-generaux/param-email.png){ width=900 }

| Champ | Description |
|---|---|
| Courriel de | Adresse de l'expéditeur. Utiliser une adresse réelle : certains serveurs rejettent les autres. |
| SMTP Serveur | Serveur qui relaie les courriels |
| SMTP Port | 465, 587 ou 25 |
| SMTP Utilisateur | Compte sur le serveur de courriel |
| SMTP Mot de passe | Mot de passe de ce compte (ou mot de passe d'application) |

## WatchDog

Le WatchDog surveille les dispositifs actifs et les tags, et avertit les contacts qui reçoivent les messages d'erreur.

![WatchDog](../../assets/parametres-generaux/param-watchdog.png){ width=900 }

| Champ | Description |
|---|---|
| Préfixe de l'objet, Objet | Sujet des messages |
| Message | Texte du courriel |
| SMS Topic | Texte de l'alerte sur le téléphone |
| Fréquence d'exécution | Période de surveillance, en minutes |
| Valider les dispositifs | Surveiller la communication avec les dispositifs |
| Valider les tags | Signaler les tags dont la valeur n'est plus mise à jour |

Un seul message regroupe tous les dispositifs et les tags en faute, au plus une fois par période. Les tags sans source (*NotAssigned*) ne sont pas surveillés.

## Contacts

Les destinataires des [notifications](notifications-et-gestion-des-evenements.md) et des messages d'erreur.

![Contacts](../../assets/parametres-generaux/param-contact.png){ width=900 }

1.  Cliquer sur **+** pour créer un contact, ou en choisir un dans la liste ;
2.  Entrer le nom ;
3.  **Courriel** : laisser vide si le contact ne veut pas de courriel ;
4.  **Texto** et **Fournisseur Texto** : voir ci-dessous ; laisser vide s'il ne veut pas d'alerte sur le téléphone ;
5.  Cocher **Envoyer les messages d'erreur** pour les alertes du WatchDog ;
6.  Sauvegarder. La poubelle efface le contact.

### Telegram et Pushover

| Fournisseur | Contenu du champ Texto |
|---|---|
| Telegram | Le *chat id* de la personne ou du groupe (un nombre), ou `@nom_du_canal`. La personne doit d'abord ouvrir le robot dans Telegram et appuyer sur **Start**. |
| Pushover | La clé d'utilisateur Pushover de la personne |

L'administrateur doit aussi enregistrer une fois, sur le serveur, le jeton du robot Telegram (`/etc/uhistorian/telegram/bot_token`) ou le jeton d'application Pushover (`/etc/uhistorian/pushover/app_token`). Le jeton n'est jamais dans la base de données. Pour Telegram :

**Raspberry Pi** :

```bash
sudo install -d -m 750 /etc/uhistorian/telegram
read -rsp "Jeton : " T; echo
printf '%s' "$T" | sudo tee /etc/uhistorian/telegram/bot_token >/dev/null; unset T
sudo chmod 600 /etc/uhistorian/telegram/bot_token
sudo bash <dossier uHistorian>/ETC/Install/uhist-db-deploy-pg/services.sh install
```

**Ordinateur (SQL Server)** :

```bash
sudo install -d -m 750 -o root -g uhsecrets /etc/uhistorian/telegram
read -rsp "Jeton : " T; echo
printf '%s' "$T" | sudo tee /etc/uhistorian/telegram/bot_token >/dev/null; unset T
sudo chgrp uhsecrets /etc/uhistorian/telegram/bot_token
sudo chmod 640 /etc/uhistorian/telegram/bot_token
sudo systemctl restart uhnotif uhwatchdog
```

Pour Pushover, utiliser le dossier `pushover` et le fichier `app_token`.

## Digital State

Un *Digital Set* donne un libellé à chaque valeur d'un tag digital (ex. : 0 = Fermé, 1 = Ouvert).

![Digital Set](../../assets/parametres-generaux/param-digital-set.png){ width=900 }

1.  Cliquer sur **+**, ou choisir un ensemble existant ;
2.  Entrer le nom, puis les valeurs et leurs états (**+** ajoute une ligne, **X** la retire) ;
3.  Sauvegarder.

Les tags qui utilisent l'ensemble sont indiqués sous la liste des états. L'ensemble **System** est protégé.

## Services uHistorian

![Services](../../assets/parametres-generaux/param-services-uhistorian.png){ width=900 }

Cette section montre l'état de chaque service, son démarrage automatique et les heures du dernier démarrage et du dernier arrêt. Les boutons permettent, dans l'ordre, de **démarrer**, **redémarrer**, **arrêter** ou **désactiver** un service. La liste est actualisée toutes les 15 secondes.

!!! warning

    Un service arrêté ne collecte, ne calcule ou n'alerte plus. Un service désactivé ne redémarre pas avec la machine.

| Service | Rôle |
|---|---|
| Calculator | Tags calculés |
| Notification | Notifications et événements |
| WatchDog | Surveillance |
| Totalizer | Totalisateurs |
| PCInfo | [Mesures du serveur](../interfaces/pc-info.md) |
| Courtier MQTT (Mosquitto) | Raspberry Pi |

Les services des interfaces MQTT et OpenWeather se contrôlent dans leurs sections respectives.
