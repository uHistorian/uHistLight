# Tags

Le tag est l'entité qui contient les données recueillies par uHistorian, sous forme de séries temporelles (*time series*). Chaque tag a un nom unique qui permet de savoir quelle donnée il contient. Les valeurs sont archivées dans la base de données et peuvent couvrir plusieurs années. On les visionne avec [Dataview](../visualisation/dataview-sur-web.md).

La source d'un tag (**Data Source**) indique d'où viennent ses valeurs :

| Data Source | Origine des valeurs |
|---|---|
| NotAssigned | Tag pas encore en usage |
| Calculation | Calculées à partir d'autres tags par une formule ou une fonction Python |
| External | Fournies par une autre source |
| Totalizer | Total d'un autre tag (ex. : volume à partir d'un débit) |
| MQTT | Reçues par l'[interface MQTT](../interfaces/mqtt.md) |
| OpenWeather | Lues par l'[interface OpenWeather](../interfaces/openweather.md) |

Les données servent au suivi des opérations, à l'analyse et aux [notifications](notifications-et-gestion-des-evenements.md).

![Liste et configuration des tags](../../assets/tags/tag-general.png){ width=900 }

La liste des tags est à gauche, et la configuration du tag sélectionné à droite, répartie en cinq onglets.

## Ajouter un tag

1.  Cliquer sur le bouton **+** sous la liste ;
2.  Remplir les champs des onglets ;
3.  Cliquer sur la disquette pour sauvegarder.

!!! info

    Le nombre maximal de tags est indiqué à la page [Paramètres](parametres-generaux.md), section Site.

## Onglet Général

| Champ | Description |
|---|---|
| Nom Tag | Nom unique. Suivre une convention, par exemple ***Préfixe:Emplacement:Mesure.Suffixe*** (ex. : `DEMO:SerreNord:Temperature.pv`). Le préfixe identifie l'entreprise ou le site ; le suffixe, le type de tag (`pv` pour une valeur mesurée, `cv` pour une valeur calculée). |
| Tag ID | Numéro attribué par le système |
| Description | Description du tag |
| Type Données | Nombre décimal (FLOAT32) ou valeur digitale |
| Digital Set | Pour un tag digital : la liste des états (voir [Paramètres](parametres-generaux.md), Digital State) |
| Unités | Unités de mesure |
| Digits | Nombre de chiffres après le point |
| Data Source | Source des valeurs (tableau ci-dessus) |
| Step Change | Coché : le graphique est tracé en escalier ; sinon en rampe |
| Instrument Tag | Identifiant utilisé par certaines interfaces |
| Desc.Courte | Description courte |
| Scan | **On** : les valeurs sont collectées et archivées ; **Off** : la collecte est arrêtée |
| Notes | Notes libres |

## Onglet Signal

Cet onglet s'applique aux tags reliés à une sonde. Certaines sondes donnent un signal électrique (ex. : 0-5 V ou 4-20 mA) qu'il faut transformer en valeur physique.

![Onglet Signal](../../assets/tags/tag-signal.png){ width=900 }

1.  Choisir la sonde dans la liste **Nom Sonde** (les sondes sont définies à la page [Devices](devices.md)) ;

2.  Entrer les paramètres du signal :

    - **Zéro** : la valeur la plus basse ;
    - **Span** : l'étendue de l'échelle ;
    - **Typique** : une valeur habituelle ;
    - **Unité Signal** : l'unité du signal brut ;

3.  Au besoin, entrer les limites **Bas Bas**, **Bas**, **Haute** et **Haute Haute** ;

4.  Entrer l'**Équation Signal à valeur**. La variable `SignalVal` représente le signal reçu. Si le champ est vide, le signal est copié tel quel.

    Exemple, un signal de 4 à 20 mA pour une pression de 0 à 100 kPa : `(SignalVal - 4) * 100 / 16`

5.  Cliquer sur **Tester** : l'équation est calculée avec la valeur **Typique** et le résultat apparaît dans **Valeur Essais**.

!!! info

    L'équation accepte les nombres, les opérateurs, les fonctions mathématiques (`sqrt`, `log`, `abs`, `min`, `max`, `round`, etc.) et les constantes `pi` et `e`. Aucune autre instruction n'est permise.

## Onglet Archive

Ces paramètres déterminent quand une valeur est ajoutée aux archives.

![Onglet Archive](../../assets/tags/tag-archive.png){ width=900 }

- **Fréquence minimale d'archivage (sec)** : une valeur est archivée au moins à cet intervalle.
- **Bande morte** : entre deux archivages périodiques, une valeur est aussi archivée si elle s'écarte de la dernière valeur archivée de plus que la bande morte. Par exemple, avec une dernière valeur de 147,2 et une bande morte de 7,2, il faut plus de 154,4 ou moins de 140,0.
- **Pct Bande morte** : bande morte en pourcentage de l'échelle (0 à 100), à activer avec la case. Les champs **Zéro** et **Span** doivent être remplis.

## Onglet Calcul

Pour un tag dont la source est *Calculation*.

![Onglet Calcul](../../assets/tags/tag-calc.png){ width=900 }

La formule peut contenir des opérateurs (+ - \* /), des fonctions mathématiques, des fonctions de la librairie de calcul et d'autres tags, écrits entre deux signes `#`.

Le bouton **Tester** calcule la formule. Le moteur de calcul évalue les tags calculés toutes les secondes ; les valeurs sont archivées selon l'onglet Archive.

### Éditeur d'équation

Le bouton **Éditeur d'équation** affiche trois listes : les fonctions mathématiques, la librairie de calcul et les tags. Double-cliquer sur un élément l'ajoute à l'équation ; remplacer ensuite les paramètres des fonctions par les bonnes valeurs.

![Éditeur d'équation](../../assets/tags/tag-equation-editor.png){ width=900 }

!!! info

    On peut ajouter des fonctions Python dans le fichier `BIN/Lib/CalcLib.py` du dossier d'installation (`/UHist/BIN/Lib` sur un ordinateur). Redémarrer ensuite le service de calcul. Une mise à jour de uHistorian remplace les programmes : conservez une copie de vos fonctions.

## Onglet Totalisateur

Un totalisateur additionne dans le temps les valeurs d'un autre tag. Par exemple, à partir d'un débit en litres par minute, il calcule le nombre de litres par jour.

![Onglet Totalisateur](../../assets/tags/tag-totalizer.png){ width=900 }

1.  Créer un tag et mettre sa source à **Totalizer** ;
2.  Dans l'onglet **Totalisateur**, choisir :
    - le **Tag Source** ;
    - la **réinitialisation** : Aucun, Quotidien, Mensuel ou Annuel ;
    - l'**unité de temps** du tag source : Seconde, Minute, Heure ou Jour (Minute pour un débit en L/min) ;
    - facultatif : la **Date de début** ;
3.  Au besoin, corriger le total avec **Nouvelle valeur** et **Mise à jour** ;
4.  Sauvegarder.

!!! info

    Les totaux quotidiens et sans réinitialisation sont mis à jour toutes les 30 secondes. Les totaux mensuels et annuels sont mis à jour une fois par jour, à 23 h 58.

## Modifier un tag

1.  Choisir le tag dans la liste ;
2.  Faire les changements dans les onglets ;
3.  Cliquer sur la disquette.

## Arrêter la collecte

Pour une sonde en réparation ou une saison d'arrêt, choisir le tag, mettre **Scan** à **Off** dans l'onglet Général, puis sauvegarder. Les données déjà enregistrées sont conservées.

## Effacer un tag

1.  Choisir le tag ;
2.  Cliquer sur la poubelle ;
3.  Cliquer sur **Confirmer**, ou sur **Fermer** pour annuler.

!!! warning

    Un tag effacé disparaît des listes, des groupes et des graphiques. Pour cesser de collecter en gardant l'historique accessible, mettez plutôt le tag à **Scan Off**.

## Rechercher un tag

Taper des caractères dans la case **Rechercher** : la liste montre les tags dont le nom ou la description les contient.
