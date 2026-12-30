# Mettre à jour uHistorian

La mise à jour conserve vos données, mots de passe, certificat et réglages. uHistorian est arrêté quelques minutes et aucune donnée n'est collectée pendant ce temps. Sur une machine virtuelle, prenez d'abord un point de contrôle.

Les commandes sont les mêmes sur un ordinateur et sur un Raspberry Pi.

1.  Copiez la nouvelle archive sur la machine.

2.  Vérifiez ce que la mise à jour ferait. Cette commande ne change rien :

    ```bash
    sudo uh-update uhistorian-VERSION.tar.gz --check
    ```

3.  Mettez à jour :

    ```bash
    sudo uh-update uhistorian-VERSION.tar.gz
    ```

La mise à jour fait une copie de sécurité de la base et des programmes, installe la nouvelle version, applique les changements à la base, puis vérifie que ce qui fonctionnait avant fonctionne encore. **En cas d'échec, la version précédente est remise automatiquement.**

| Option | Effet |
|---|---|
| `--check` | Montre ce qui serait fait, sans rien changer |
| `--test-rollback` | Essaie la mise à jour et le retour à la version précédente |
| `--force` | Permet de réinstaller la même version ou une version plus ancienne |

!!! info

    Si la commande `uh-update` n'existe pas encore (système installé avec un des premiers kits d'essai), décompressez la nouvelle archive et lancez `sudo ./uhistorian-VERSION/update.sh`.

!!! warning

    N'éteignez pas la machine pendant la mise à jour. Une coupure de courant est le seul cas où la version précédente n'est pas remise automatiquement.

## Où trouver les copies et les journaux

| | Ordinateur (SQL Server) | Raspberry Pi |
|---|---|---|
| Copie des programmes | `/var/backups/uhistorian-update` | `/var/backups/uhistorian-update` |
| Copie de la base | `/UHist/DATA/SQLBackup` | avec la copie des programmes |
| Journal | `/var/log/uhistorian-update.log` | `/var/log/uhistorian-update.log` |

Les copies des deux dernières mises à jour sont conservées. Sur un Raspberry Pi, la vérification attend aussi qu'une nouvelle valeur soit enregistrée et affiche un avertissement si aucune n'arrive.
