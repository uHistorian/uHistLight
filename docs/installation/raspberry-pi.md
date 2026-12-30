# Installation sur un Raspberry Pi (PostgreSQL)

Cette procédure installe uHistorian, la base PostgreSQL, le site web, le service REST et, au choix, un courtier MQTT et la sauvegarde nocturne sur un Raspberry Pi.

## Ce qu'il vous faut

| Élément | Détail |
|---|---|
| Ordinateur | Raspberry Pi 4 ou 5 |
| Système | Ubuntu Server 24.04 LTS, 64 bits |
| Stockage | Au moins 4 Go libres. Un disque SSD USB est préférable à une carte SD. |
| Sauvegarde | Facultatif : une clé USB, qui sera **effacée** |
| Compte | Votre compte Ubuntu, avec les droits `sudo` |

## Installer

1.  Copiez `uhistorian-VERSION.tar.gz` sur le Pi, dans votre dossier personnel.

2.  Décompressez-le et lancez l'installateur, **sans `sudo`** :

    ```bash
    tar xzf uhistorian-VERSION.tar.gz
    bash uhistorian-VERSION/install_pi.sh
    ```

3.  Répondez aux questions, toutes posées au début :

    1.  le fuseau horaire ;
    2.  la sauvegarde : la clé USB à préparer et la phrase secrète de chiffrement (12 caractères ou plus) ;
    3.  le nom et le mot de passe (8 caractères ou plus) de l'administrateur du site web ;
    4.  l'installation du courtier MQTT Mosquitto et le mot de passe du compte `uh_mosquito` utilisé par les capteurs ;
    5.  un autre nom pour le Pi (ex. : pour un VPN), ou Entrée.

4.  Confirmez. L'installation prend de 10 à 30 minutes ; le détail va dans `~/uhist-install.log`.

!!! warning

    Conservez la phrase secrète de sauvegarde ailleurs (gestionnaire de mots de passe). Sans elle, les copies de la clé USB sont perdues.

!!! warning

    Le dossier décompressé **devient l'installation** : ne le supprimez pas et ne le renommez pas.

Si une étape échoue, corrigez la cause et relancez la même commande : ce qui est déjà fait est conservé.

## Vérifier le résultat

À la fin, l'installateur affiche l'adresse du site, `https://<adresse du Pi>/`. Le certificat étant auto-signé, le navigateur affiche un avertissement à la première visite. Le certificat public est `/etc/ssl/uhistorian/uhistorian.crt`.

Pour vérifier les services :

```bash
sudo bash ~/uhistorian-VERSION/ETC/Install/uhist-db-deploy-pg/services.sh status
```

L'état des services est aussi visible dans le site, à la page [Paramètres](../manuel-d-utilisation/configuration/parametres-generaux.md), section **Services uHistorian**.

## Remplacer un Raspberry Pi

Branchez la clé USB de sauvegarde sur le nouveau Pi avant de lancer `install_pi.sh` : l'installateur propose de restaurer la copie la plus récente. La clé OpenWeather et les jetons Telegram et Pushover ne font pas partie des copies ; il faut les saisir de nouveau. Voir [Sauvegarde et restauration](../manuel-d-utilisation/maintenance/sauvegarde-et-restauration.md).
