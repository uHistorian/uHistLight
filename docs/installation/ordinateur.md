# Installation sur un ordinateur (SQL Server)

Cette procédure installe uHistorian, SQL Server, le site web et le service REST sur un même ordinateur Ubuntu, physique ou virtuel. Vous taperez une dizaine de commandes et répondrez à deux questions.

## Ce qu'il vous faut

| Élément | Détail |
|---|---|
| Ordinateur | Ubuntu Server 24.04 LTS fraîchement installé, 64 bits (x86-64). Une machine virtuelle convient. |
| Mémoire et disque | 4 Go de RAM et 20 Go de disque libre conseillés. L'installateur refuse de démarrer sous 2 Go de RAM ou 8 Go de disque libre. |
| Compte | Un utilisateur normal avec les droits `sudo` (pas `root`). |
| Réseau | Accès Internet à `github.com`, `packages.microsoft.com`, `pypi.org` et aux miroirs Ubuntu. |
| Précaution | Sur une machine virtuelle, faire un instantané (point de contrôle) avant de commencer. |

!!! warning

    SQL Server est installé **sur le même ordinateur** ; un SQL Server distant n'est pas pris en charge. L'édition **Developer**, installée par défaut, est gratuite mais n'est pas permise en production. Pour un système de production, utilisez l'option `--edition Express` (gratuite, 10 Go par base) ou une édition payante.

## Préparer l'ordinateur

La base de données enregistre des horodatages : une horloge fausse donne des données fausses.

```bash
sudo apt update && sudo apt upgrade -y
sudo timedatectl set-timezone America/Toronto     # votre fuseau horaire
timedatectl status                                # "System clock synchronized: yes"
```

Redémarrez (`sudo reboot`) si Ubuntu le demande.

## Installer

1.  Copiez `uhistorian-VERSION.tar.gz` et `SHA256SUMS` sur l'ordinateur, puis vérifiez et décompressez l'archive :

    ```bash
    sha256sum -c SHA256SUMS --ignore-missing      # doit afficher : OK
    tar xzf uhistorian-VERSION.tar.gz
    cd uhistorian-VERSION
    ```

2.  Lancez l'installateur :

    ```bash
    sudo ./install.sh
    ```

3.  Répondez aux questions :

    - le **nom d'utilisateur** de l'administrateur du site web ;
    - son **mot de passe**, saisi deux fois ;
    - facultatif : un **nom d'hôte public** (ex. : nom DDNS), pour joindre le service REST depuis l'extérieur. Appuyez sur Entrée pour l'ignorer.

4.  L'installateur exécute sept étapes, une ligne pour chacune, et s'arrête au premier problème : vérification de l'ordinateur, copie du kit dans `/UHist`, SQL Server, base de données, services, site web et service REST, validation.

Tous les autres mots de passe, la clé du service REST et le certificat HTTPS sont générés automatiquement et enregistrés sous `/etc/uhistorian` et `/etc/ssl/uhistorian`.

## Vérifier le résultat

À la fin, l'installateur affiche un résumé avec l'adresse du site. Ouvrez `http://<adresse de l'ordinateur>/` dans un navigateur du même réseau et connectez-vous avec l'administrateur créé.

Les mêmes contrôles peuvent être refaits à tout moment, depuis le dossier du kit :

```bash
sudo ./install.sh validate                  # base, services, site web, service REST et secrets
sudo systemctl status 'uh*'                 # état des services uHistorian
sudo systemctl status apache2 mssql-server  # serveur web et base de données
```

## Où se trouvent les choses

| Emplacement | Contenu |
|---|---|
| `/UHist/BIN`, `/UHist/WEB`, `/UHist/ETC` | Les programmes |
| `/UHist/DATA`, `/UHist/LOG` | Données, sauvegardes et journaux |
| `/etc/uhistorian` | Mots de passe et clés. **Ne jamais les copier dans un courriel ou un billet de support.** |
| `/etc/ssl/uhistorian` | Certificat HTTPS `uhistorian.crt` et sa clé privée. Seul le fichier `.crt` se copie ailleurs. |

## En cas de problème

| Symptôme | Que faire |
|---|---|
| L'installateur s'est arrêté | Corriger la cause affichée, puis relancer `sudo ./install.sh`. Détails : `/var/log/uhistorian-install.log` (option `--verbose` pour tout voir à l'écran). |
| Une première tentative a créé la base puis a échoué | Si vous êtes certain qu'elle ne contient rien à conserver : `sudo ./install.sh --reset-db` (demande de taper `DELETE`). |
| Le site affiche « Internal Server Error » | `sudo tail -40 /var/log/apache2/error.log` |
| Un service ne démarre pas | `sudo journalctl -u <nom du service> -n 50`. SQL Server doit démarrer en premier. |

!!! info

    Le site web utilise HTTP (port 80) : gardez l'ordinateur sur un réseau de confiance. Le service REST de l'application iPhone utilise HTTPS (port 443) avec un certificat auto-signé, voir [Dataview sur iPhone](../manuel-d-utilisation/visualisation/dataview-sur-iphone.md).
