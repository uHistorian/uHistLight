# Interface MQTT

L'interface MQTT s'abonne à un courtier (*broker*) MQTT et enregistre les valeurs publiées par vos capteurs. Sur un Raspberry Pi, l'installateur peut mettre en place le courtier **Mosquitto** (port 1883, compte `uh_mosquito`, mot de passe obligatoire, sans TLS, pour le réseau local). Ailleurs, utilisez votre propre courtier.

## Publier des mesures

Chaque message contient **un nombre** (ex. : `21.5`) publié sur un *topic* de la forme :

```
uhist/<dispositif>/<mesure>
```

Exemple : `uhist/serre-nord/temperature`. Tout autre contenu (texte, JSON) est refusé.

Au premier message d'un nouveau topic, si la création automatique est activée, uHistorian crée :

- un **tag** nommé d'après le topic (`uhist:serre-nord:temperature.pv`) ;
- un **dispositif** (`serre-nord`), actif mais non approuvé ;
- une **sonde** (`uhist.serre-nord.temperature`), reliée au tag.

Vérifiez ensuite le dispositif, donnez-lui une description et approuvez-le à la page [Devices](../configuration/devices.md). Vous pouvez renommer le tag et ajuster ses unités à la page [Tags](../configuration/tags.md). L'équation **Signal à valeur** du tag s'applique au nombre reçu.

## Créer une interface

Ouvrir **Paramètres > Interface MQTT**.

![Interface MQTT](../../assets/interfaces-mqtt/param-mqtt-instance.png){ width=900 }

1.  Cliquer sur **+** ;
2.  Remplir les champs :

| Champ | Description |
|---|---|
| Nom | Nom de l'interface |
| Active (service démarré) | Démarre le service de l'interface |
| Adresse, Port | Adresse du courtier (`127.0.0.1` s'il est sur la même machine) et port (1883) |
| Keep-alive (s) | De 10 à 3600 secondes |
| Certificat CA (TLS) | Chemin du certificat ; vide : pas de TLS |
| Utilisateur, Mot de passe | Compte du courtier. Laisser le mot de passe vide conserve celui déjà enregistré. |
| Client ID | Vide : attribué automatiquement |
| Filtres d'abonnement | Un topic par ligne (1 à 20), par défaut `uhist/#` |
| Créer un tag pour un nouveau topic | Création automatique des tags |
| Zéro, Étendue, Typique, Décim. | Valeurs par défaut des nouveaux tags |

3.  Sauvegarder.

Les boutons sous le formulaire permettent d'enregistrer, de redémarrer, d'arrêter ou d'effacer l'interface. Le mot de passe est conservé dans un fichier protégé sur le serveur, jamais dans la base de données.

## Dépannage

- Vérifiez que l'état de l'interface est **active** ;
- consultez la page [Messages](../configuration/messages.md) ;
- consultez le journal du service : `sudo journalctl -u uhmqtt<numéro> -n 50` (le numéro est celui de l'instance) ;
- un tag à **Scan Off** ne reçoit plus de valeurs.
