# uHistorian — Scripts de gestion des services Ubuntu

Scripts bash de gestion des services uHistorian sur Ubuntu. Tous les scripts détectent automatiquement les services dont le nom commence par `uh` dans `/lib/systemd/system`, et incluent également `apache2.service`.

## Lancer les scripts

Sur le serveur, sous `uhadmin` : les scripts utilisent `sudo` eux-mêmes. Les lancer avec
`bash`, ou directement :

```bash
bash /UHist/BAT/restart-uh-services.bat
/UHist/BAT/restart-uh-services.bat          # le dépôt les marque exécutables
```

Le code arrive par `git pull` (`Documentation/Deployment/PrerequisSysteme.md`, « Mise à jour
ultérieure du code »). Le dépôt marque déjà ces trois scripts comme exécutables : **ne pas
faire de `chmod`** sur le serveur, car le changement de droits apparaîtrait comme une
modification locale du dépôt dans `git status`.

### États des services

Les menus affichent l'état de chaque service, donné par `systemctl is-active` :

| État affiché | Signification |
|---|---|
| `[running]` | Le service tourne |
| `[restarting]` | systemd le redémarre après un échec (`Restart=on-failure`), peut-être en boucle (ex. base de données inaccessible, code de sortie 1) |
| `[failed]` | Arrêté sur une erreur, sans redémarrage (ex. code de sortie 78 : erreur de configuration d'un service de base — mot de passe absent — ou de l'interface MQTT). Voir ses logs avec `show-logs-uh-services.bat` |
| `[stopped]` | Arrêté normalement |

---

## restart-uh-services.bat

Redémarre un ou plusieurs services uHistorian.

### Utilisation

```bash
# Interactif — affiche le menu de sélection
/UHist/BAT/restart-uh-services.bat

# Redémarre tous les services sans menu
/UHist/BAT/restart-uh-services.bat all
```

### Fonctionnement

**Étape 1 — Sélection du service**

```
========================================
  uHistorian Services
========================================

  [ 1]  uhmqttecoflow.service       uH MQTT EcoFlow Interface Service
  [ 2]  uhmqttgeneric.service        uH MQTT Generic Interface Service
  [ 3]  apache2.service              Apache2 Web Server
  ...

  [ 0]  Restart ALL services (normal mode)

========================================
  Your choice :
```

- Passer `all` en argument redémarre tous les services directement, sans afficher le menu.
- Entrer `0` au menu redémarre tous les services en mode normal (sans sous-menu).
- Entrer un numéro affiche le sous-menu de mode pour ce service.

**Étape 2 — Mode de démarrage** (service individuel seulement)

```
  [1]  Normal  — restart as systemd service
  [2]  Verbose — run in foreground, live output (Ctrl+C to stop)
  [3]  Debug   — run in foreground with Python -v flag (Ctrl+C to stop)
```

| Mode | Description |
|---|---|
| Normal | `systemctl restart` — le service reprend en arrière-plan |
| Verbose | Arrête le service et exécute la commande directement dans le terminal — output visible en temps réel |
| Debug | Idem Verbose, avec le flag Python `-v` qui affiche les imports et appels internes |

En modes Verbose et Debug, la commande est lancée **comme par le service** : la ligne
`ExecStart` du fichier `.service`, sous le compte de `User=` (ex. `uhservice`, qui lit les
secrets de `/etc/uhistorian` ; `root` si la ligne est absente), dans le dossier de
`WorkingDirectory=`. Le menu affiche le compte, le dossier et la commande avant de lancer.

- Debug ajoute `-v` juste après l'interpréteur Python, quel que soit son chemin (`python3`,
  ou le venv `/opt/uhistorian/venv/<composant>/bin/python`). Si la commande ne commence pas
  par Python, le script le signale et lance en mode Verbose.
- Si le dossier de `WorkingDirectory=` n'existe pas, le script s'arrête avant d'arrêter le
  service.
- `Ctrl+C` arrête le programme ; le script affiche ensuite la commande pour relancer le
  service, qui ne redémarre pas tout seul.

> Les modes Verbose et Debug sont conçus pour les services Python (`uh*`). Pour `apache2.service`, utiliser uniquement le mode Normal.

> En mode Verbose/Debug, le service ne redémarre **pas** automatiquement après `Ctrl+C`. Utiliser `sudo systemctl start <service>` ou ce même script en sélectionnant `<service>` en mode normal pour le relancer.

---

## stop-uh-services.bat

Arrête un ou plusieurs services uHistorian. **Liste uniquement les services qu'on peut arrêter** : ceux qui tournent (`[running]`), et ceux que systemd est en train de redémarrer (`[restarting]`, par exemple un service qui échoue en boucle). `apache2.service` est inclus s'il tourne. Un service `[failed]` ou `[stopped]` est déjà arrêté : il n'apparaît pas.

### Utilisation

```bash
# Interactif — affiche le menu de sélection
/UHist/BAT/stop-uh-services.bat

# Arrête tous les services sans menu
/UHist/BAT/stop-uh-services.bat all
```

### Fonctionnement

```
========================================
  uHistorian Services
========================================

  [ 1]  uhmqttecoflow.service               [running]    uH MQTT EcoFlow Interface Service
  [ 2]  uhmqttgeneric.service               [restarting] uH MQTT Generic Interface Service
  [ 3]  apache2.service                     [running]    Apache2 Web Server

  [ 0]  Stop ALL services

========================================
  Your choice :
```

- Seuls les services `[running]` ou `[restarting]` apparaissent dans la liste (`apache2.service` inclus).
- Passer `all` en argument les arrête tous directement, sans afficher le menu.
- Entrer `0` au menu les arrête tous.
- Le statut final affiché est `OK (stopped)` ou `ERROR`.

---

## show-logs-uh-services.bat

Affiche les logs d'un service via `journalctl`. Indique l'état de chaque service dans la liste : `[running]`, `[restarting]`, `[failed]` ou `[stopped]` (voir *États des services*). Un service `[failed]` ou `[restarting]` est souvent celui dont on veut lire les logs.

### Utilisation

```bash
/UHist/BAT/show-logs-uh-services.bat
```

### Fonctionnement

**Étape 1 — Sélection du service**

```
========================================
  uHistorian Services
========================================

  [ 1]  uhmqttecoflow.service               [running]    uH MQTT EcoFlow Interface Service
  [ 2]  uhmqttgeneric.service               [failed]     uH MQTT Generic Interface Service
  [ 3]  apache2.service                     [running]    Apache2 Web Server

========================================
  Your choice :
```

**Étape 2 — Mode d'affichage des logs**

```
  [1]  Follow live logs       (Ctrl+C to exit)
  [2]  Last 50 lines
  [3]  Last 200 lines
  [4]  Since last boot
```

| Mode | Commande équivalente |
|---|---|
| Follow live logs | `journalctl -u <service> -f` |
| Last 50 lines | `journalctl -u <service> -n 50` |
| Last 200 lines | `journalctl -u <service> -n 200` |
| Since last boot | `journalctl -u <service> -b` |

Autres journaux, hors de ce script :

- **Apache** : `journalctl -u apache2` ne montre que le démarrage et l'arrêt. Les erreurs
  de Django et des API Flask (mod_wsgi) sont dans `/var/log/apache2/error.log`
  (`sudo tail -n 50 /var/log/apache2/error.log`).
- **Services uHistorian** : en plus du journal systemd (ce script), `UHistLib` écrit un
  fichier par jour, `/UHist/LOG/UHistLib_AAAA-MM-JJ.log`, et les erreurs dans la table
  `MessageLog` de la base. Lecture : `tail -n 50 /UHist/LOG/UHistLib_$(date +%F).log`
  (`uhadmin` est membre du groupe `uhservice`). Avant la correction de `Config.py`
  (`strLogDir` défini aussi sous Linux), aucun fichier n'était écrit sur les serveurs.
