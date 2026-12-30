# Interface OpenWeather

L'interface OpenWeather lit périodiquement la météo d'un lieu sur le service [OpenWeather](https://openweathermap.org/) et l'enregistre dans des tags. Il faut une **clé API** OpenWeather et un accès Internet.

## Ajouter un site météo

Ouvrir **Paramètres > Interface Open Weather**.

![Site météo](../../assets/interfaces-openweather/param-openweather-site.png){ width=900 }

1.  Cliquer sur **+** ;
2.  Remplir les champs :

| Champ | Description |
|---|---|
| Nom | Nom du site météo |
| SiteID | Identifiant unique (20 caractères au maximum), repris dans le nom des tags |
| Active (service démarré) | Démarre la lecture |
| Latitude, Longitude | Coordonnées en format décimal (ex. : 46.00 et -74.20) |
| Intervalle (s) | De 60 à 3600 secondes ; 300 par défaut |
| Clé API OpenWeather | Commune à tous les sites. Laisser vide conserve la clé enregistrée. |
| Créer les tags manquants | Crée automatiquement les tags du site |

3.  Sauvegarder.

La clé API est conservée dans un fichier protégé sur le serveur et n'est jamais réaffichée.

## Tags du site

| Instrument Tag | Mesure | Unité |
|---|---|---|
| `OW_Temp.<SiteID>` | Température actuelle | °C |
| `OW_TempMin.<SiteID>` | Température minimum | °C |
| `OW_TempMax.<SiteID>` | Température maximum | °C |
| `OW_Humidity.<SiteID>` | Humidité | % |
| `OW_Pressure.<SiteID>` | Pression atmosphérique | kPa |
| `OW_WindSpeed.<SiteID>` | Vitesse du vent | km/h |
| `OW_WindDir.<SiteID>` | Direction du vent | ° |

Les boutons sous le formulaire permettent d'enregistrer, de redémarrer, d'arrêter ou d'effacer le site.
