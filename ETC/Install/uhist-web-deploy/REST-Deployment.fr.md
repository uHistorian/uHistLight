# Service REST uHistorian : déploiement

Le service REST (`REST.py`) est ce avec quoi l'**application iPhone DataView** communique. C'est une application Flask
servie par Apache (`mod_wsgi`) en **HTTPS** sur le port 443. Il n'a pas de service à lui : quand Apache tourne, REST tourne.

Sur un nouvel ordinateur, `install.sh` (étape 6) le déploie pour vous. Cette page explique ce qu'il fait, où sont
les fichiers, et comment vérifier, renouveler ou réparer.

## 1. Fonctionnement

- L'application se connecte avec `POST /login` et un corps JSON `{"username": "...", "password": "..."}`. Les comptes
  sont les **comptes du site web** (table `scadmin_scuser`) : créer un utilisateur sur le site web, l'utiliser sur le téléphone.
- La réponse contient un **jeton JWT**, valide 8 heures, envoyé ensuite dans l'en-tête
  `Authorization: Bearer <jeton>`. L'application ne conserve pas le mot de passe.
- Le service lit la base avec le compte SQL `uhdb_rest` (accès en lecture).

| Route | Rôle |
|---|---|
| `POST /login` | Connexion, retourne le jeton |
| `/taggroup/`, `/taggrouptag/<groupid>/` | Groupes de tags et leurs tags |
| `/tagvalue/<tagname>/`, `/tagname/<tagname>/`, `/tagvalue2/<tagid>/` | Valeur courante d'un tag |
| `/tagseries/<tagname>/<hours>/`, `/tagseries2/<tagname>/<start>/<end>/` | Historique d'un tag |
| `/tagdetail/<tagname>/` | Définition d'un tag |
| `/notifstatus/<id>/<status>/` | Activer ou désactiver une notification |

## 2. Où sont les choses

| Quoi | Où |
|---|---|
| Code | `/UHist/WEB/FLASK/REST/REST.py`, `REST.wsgi` |
| Environnement Python | `/UHist/WEB/venv` (partagé avec le site Django) |
| Bibliothèque utilisée par `REST.py` | `/UHist/BIN/Lib/UHistLib.py` |
| Hôte virtuel Apache | `/etc/apache2/sites-available/uhistorian-ssl.conf` (écrit par `deploy_rest.sh`) |
| Clé de signature JWT | `/etc/uhistorian/rest/jwt_secret` (`root:uhsecrets`, 640) |
| Mot de passe SQL de `uhdb_rest` | `/etc/uhistorian/sql/uhdb_rest` (`root:uhsecrets`, 640) |
| Certificat (public) | `/etc/ssl/uhistorian/uhistorian.crt` (644) : le fichier copié sur l'iPhone |
| Certificat (clé privée) | `/etc/ssl/uhistorian/uhistorian.key` (600) : ne quitte jamais l'ordinateur |
| Journaux | `/var/log/apache2/uhrest_error.log`, `uhrest_access.log` ; déploiement : `/var/log/uhistorian-rest-deploy.log` |

Le compte qui exécute le service, `www-data`, est membre du groupe `uhsecrets`, ce qui lui permet de lire
les deux fichiers secrets. Apache doit être **redémarré** (et non rechargé) après ce changement de groupe.

## 3. Déploiement

Prérequis : la base, `deploy_uhist.sh` et `deploy_uhistorian_web.sh` sont faits (`install.sh` fait tout dans l'ordre).

```bash
sudo /UHist/ETC/Install/uhist-web-deploy/deploy_rest.sh --dry-run     # montre ce qui serait fait
sudo /UHist/ETC/Install/uhist-web-deploy/deploy_rest.sh
```

| Option | Sens |
|---|---|
| `--server-name NOM` | Nom du serveur (par défaut : nom court de l'hôte). Il doit figurer dans le certificat. |
| `--alt VALEUR` | Nom ou adresse supplémentaire dans le certificat (nom DDNS, IP publique). Répétable. |
| `--regen-cert` | Remplace le certificat (voir la section 4) |
| `--reset-jwt` | Génère une nouvelle clé de signature : chaque téléphone doit se reconnecter |
| `--skip-apt`, `--skip-firewall` | N'installe pas les paquets / n'ouvre pas le port 443 dans UFW |
| `--dry-run` | Ne change rien, affiche ce qui serait fait |

Le script peut être relancé sans risque : un certificat et une clé existants sont conservés. Dans l'ordre, il :

1. installe Apache, `mod_wsgi` et `openssl` si nécessaire, et active les modules Apache `ssl`, `headers`, `wsgi` ;
2. crée le certificat avec `generate_cert.sh` (conservé s'il existe déjà) ;
3. crée la clé JWT, directement dans son fichier, sans jamais l'afficher (conservée si elle existe déjà) ;
4. vérifie que `www-data` lit les deux fichiers secrets et `UHistLib` (une ACL n'est ajoutée que si nécessaire) ;
5. écrit et active l'hôte virtuel, vérifie la configuration et redémarre Apache ;
6. ouvre le port 443 si le pare-feu UFW est actif ;
7. **teste** le service : il envoie une connexion d'un utilisateur inconnu à `https://localhost/login` et attend
   **HTTP 401**. Cette réponse prouve que le certificat, Apache, la clé et la base fonctionnent
   (un 500 indique un problème de base ou de secret).

## 4. Le certificat et l'iPhone

Le certificat est **auto-signé**, valide 10 ans. Il contient le nom de l'hôte, `localhost`, chaque adresse IP
de l'ordinateur et les noms donnés avec `--alt`. L'application doit utiliser l'un de ces noms ou adresses.

```bash
openssl x509 -in /etc/ssl/uhistorian/uhistorian.crt -noout -subject -enddate -ext subjectAltName
openssl x509 -in /etc/ssl/uhistorian/uhistorian.crt -noout -fingerprint -sha256
```

- **Installer sur le téléphone** : copier `uhistorian.crt` sur l'iPhone, installer le profil, puis l'activer dans
  *Réglages > Général > Informations > Réglages de confiance du certificat*. Voir le guide développeur DataView (section 4).
- **Si l'adresse IP de l'ordinateur change**, le certificat ne correspond plus. Le remplacer, redémarrer
  Apache (le script s'en charge) et réinstaller le nouveau fichier sur chaque téléphone :

  ```bash
  sudo /UHist/ETC/Install/uhist-web-deploy/deploy_rest.sh --regen-cert
  ```

  L'ancien certificat est conservé à côté du nouveau (`uhistorian.crt.old.<date>`).
- **Une IP publique dynamique** se gère mieux avec un nom DDNS ajouté dès le départ (`--alt nom.exemple.net`).
- **La revue de l'App Store** exige un certificat reconnu sans installation (par exemple Let's Encrypt), sur un
  serveur joignable depuis Internet. Un certificat auto-signé convient à vos propres téléphones.

## 5. Équivalent manuel

Ce que fait `deploy_rest.sh` peut se faire à la main, pour comprendre ou réparer :

```bash
sudo a2enmod ssl headers wsgi
sudo /UHist/ETC/Install/uhist-web-deploy/generate_cert.sh --host $(hostname -s)
sudo install -d -o root -g uhsecrets -m 750 /etc/uhistorian/rest
python3 -c "import secrets,sys; sys.stdout.write(secrets.token_urlsafe(64))" | sudo tee /etc/uhistorian/rest/jwt_secret >/dev/null
sudo chown root:uhsecrets /etc/uhistorian/rest/jwt_secret && sudo chmod 640 /etc/uhistorian/rest/jwt_secret
sudo usermod -aG uhsecrets www-data
# hôte virtuel : copier /etc/apache2/sites-available/uhistorian-ssl.conf d'une installation qui fonctionne, puis :
sudo a2ensite uhistorian-ssl && sudo apache2ctl configtest && sudo systemctl restart apache2
```

## 6. Tester depuis un ordinateur

```bash
read -rp "Utilisateur : " U; read -rsp "Mot de passe : " PW; echo
printf '{"username":"%s","password":"%s"}' "$U" "$PW" | \
  curl -s --cacert /etc/ssl/uhistorian/uhistorian.crt https://<nom ou adresse du serveur>/login \
       -H 'Content-Type: application/json' -d @-
```

La réponse contient `token` et `expires_in` (28800 secondes). Ensuite :

```bash
curl -s --cacert /etc/ssl/uhistorian/uhistorian.crt -H "Authorization: Bearer <jeton>" https://<serveur>/taggroup/
```

Ne jamais taper un mot de passe directement dans une ligne de commande (il reste dans l'historique du shell).

## 7. Notes de sécurité

- La clé JWT et les mots de passe SQL ne sont jamais affichés, envoyés par courriel ni mis dans un billet de support.
  Quiconque possède la clé JWT peut fabriquer de faux jetons : si elle est exposée, lancer `deploy_rest.sh --reset-jwt`.
- Le port 443 ne devrait être joignable que depuis votre réseau. Pour utiliser l'application depuis l'extérieur,
  un VPN est plus sûr que la redirection du port sur le routeur.
- L'en-tête HSTS est désactivé volontairement (voir l'hôte virtuel) : l'activer seulement quand tous les clients ont installé le certificat.

## 8. Dépannage

| Symptôme | Cause et correction |
|---|---|
| HTTP 500 sur `/login` | `sudo tail -40 /var/log/apache2/uhrest_error.log`. Causes habituelles : mot de passe de `uhdb_rest` erroné ou illisible, `UHistLib` illisible par `www-data`, table `scadmin_scuser` absente. |
| `No permission to read .../jwt_secret` dans le journal d'erreurs | `www-data` n'est pas dans le groupe `uhsecrets`, ou le fichier n'est pas `root:uhsecrets` 640. Corriger, puis **redémarrer** Apache. |
| Aucune réponse sur le port 443 | `sudo apache2ctl -S` et `sudo ss -ltnp \| grep :443`. Un autre site (`default-ssl`) peut tenir le port : `sudo a2dissite default-ssl`. |
| HTTP 401 pour un bon utilisateur | L'utilisateur doit exister et être actif sur le site web ; le mot de passe est celui du site web. |
| L'iPhone indique « Échec de la connexion sécurisée » | Le certificat n'est pas approuvé sur le téléphone (l'installer, l'activer dans les réglages de confiance) ou l'adresse utilisée par l'application n'est pas dans le certificat. |
| Apache signale `AH01909` | Le nom de l'hôte virtuel n'est pas un nom du certificat. Lancer `deploy_rest.sh --server-name <un nom du certificat>`. |
