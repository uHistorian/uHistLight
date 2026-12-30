# Sauvegarde et restauration

## Raspberry Pi (PostgreSQL)

Chaque nuit à 0 h 30, uHistorian copie la base de données, vérifie son intégrité et fait son entretien. Les copies vont :

- sur le Pi, dans `/var/backups/uhistorian` (les 2 dernières) ;
- sur la clé USB préparée pour uHistorian (7 copies quotidiennes et 4 hebdomadaires, **chiffrées**).

La clé n'est utilisée que pendant la tâche : on peut la débrancher le reste du temps et alterner plusieurs clés. Le résultat de chaque sauvegarde apparaît à la page [Messages](../configuration/messages.md) (programme *Backup*) ; en cas d'échec, les contacts qui reçoivent les messages d'erreur sont avertis.

Les commandes se lancent depuis le dossier `ETC/Install/uhist-db-deploy-pg` de l'installation :

| Commande | Effet |
|---|---|
| `sudo bash backup.sh format /dev/sdX` | Prépare une clé USB : **efface son contenu** (demande confirmation) |
| `sudo bash backup.sh install` | Met en place la tâche de nuit et la phrase secrète |
| `sudo bash backup.sh now` | Fait une sauvegarde immédiatement |
| `sudo bash backup.sh status` | Prochaine exécution, derniers résultats et copies disponibles |
| `sudo bash backup.sh restore [FICHIER]` | Restaure dans une base séparée, `uhist_restore`, sans toucher à la base en service |
| `sudo bash backup.sh replace [FICHIER]` | Restaure puis met la copie en service (demande confirmation) ; la base précédente est conservée sous un autre nom |
| `sudo bash backup.sh remove` | Retire la tâche ; les copies sont conservées |

Sans nom de fichier, la copie la plus récente est utilisée.

!!! warning

    Conservez la phrase secrète ailleurs que sur le Pi (gestionnaire de mots de passe). Sans elle, les copies de la clé USB ne peuvent pas être lues.

!!! info

    Les copies ne contiennent pas la clé OpenWeather ni les jetons Telegram et Pushover.

## Ordinateur (SQL Server)

La tâche **SC_Database_Maintenance** de l'agent SQL Server s'exécute chaque nuit à 0 h 30 : vérification de la base, entretien des index et des statistiques, puis copie complète dans :

```
/UHist/DATA/SQLBackup/UHIST_<aaaammjj>.bak
```

!!! warning

    Ces copies ne sont **pas purgées automatiquement** et restent sur le même disque que la base. Copiez-les régulièrement ailleurs et effacez les plus anciennes pour ne pas remplir le disque.

La restauration se fait avec les outils habituels de SQL Server.
