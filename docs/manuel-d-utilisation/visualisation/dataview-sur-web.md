# Dataview sur Web

Dataview sur Web permet de visualiser vos données et d'en tirer toute la valeur :

- jusqu'à **8 tags** sur un même graphique ;
- des valeurs actuelles et un rafraîchissement automatique ;
- des affichages enregistrés, que l'on retrouve à la session suivante ;
- des statistiques sur la période affichée ;
- l'exportation vers Excel (.xlsx) ou CSV.

Une combinaison de tags s'enregistre sous forme d'**affichage**. Les tags sont classés par [groupes de tags](../configuration/groupes-de-tags.md), ce qui simplifie la recherche.

![Dataview](../../assets/dataview-sur-web/dataview.png){ width=900 }

L'écran comprend la liste des affichages (en haut à gauche), la liste des tags (en bas à gauche), la barre de l'affichage et de la période, les valeurs des tags et le graphique.

## Consulter un affichage

1.  Cliquer sur l'icône **Dataview** de l'écran principal ;

2.  Choisir un affichage dans la liste. Par défaut, la période est de 1 heure ;

3.  Chaque tag de l'affichage a une carte avec sa description, sa valeur actuelle et l'horodate de cette valeur. La courbe a la même couleur que la carte.

## Choisir la période

| Commande | Effet |
|---|---|
| **1h, 8h, 1j, 1s, 1m** | Durée affichée : 1 heure, 8 heures, 1 jour, 1 semaine, 1 mois |
| Champs de début et **À** | Période précise (date et heure) |
| Flèches **<** et **>** | Reculer ou avancer d'une période |
| Bouton de rafraîchissement | Relire les données de la période affichée |
| Bouton calendrier (**Maintenant**) | Ramener la fin à maintenant en gardant la durée choisie |
| **Auto** | Rafraîchir toutes les 5 secondes |
| **Interpolation** | Relier ou non la courbe là où des données manquent |

Une période longue contient plus de données et prend plus de temps à afficher.

## Lire le graphique

- Placer la souris sur la courbe pour voir les valeurs à un instant ;
- glisser la souris sur le graphique pour **zoomer**, puis cliquer sur **Réinitialiser le zoom** ;
- cliquer sur un tag dans la légende pour masquer ou afficher sa courbe ;
- cocher **Multi. axes Y** pour donner à chaque tag son propre axe vertical ;
- cliquer sur le bouton **Maximiser** (en haut à droite du graphique) pour agrandir le graphique.

## Statistiques

L'onglet **Statistiques** donne pour chaque tag, sur la période affichée : le nombre de points, le minimum, le maximum, l'étendue, la moyenne, la médiane, l'écart-type, la première et la dernière valeur, la variation, l'intervalle médian entre les points et le nombre de trous dans les données.

![Statistiques](../../assets/dataview-sur-web/dataview-stats.png){ width=900 }

## Créer un affichage

1.  Cliquer sur le bouton **+** sous la liste des affichages ;

2.  Donner un nom à l'affichage et choisir ses options :

    - **Publique** : les autres utilisateurs voient cet affichage ;
    - **Lecture Seul.** : les autres utilisateurs ne peuvent pas le modifier ni le supprimer ;
    - **Multi. axes Y** : un axe vertical par tag ;

3.  Dans la liste des tags, ouvrir un groupe avec le bouton **+** et cocher les tags voulus (8 au maximum) ;

4.  Cliquer sur le bouton **Sauvegarder** (disquette).

## Modifier un affichage

1.  Choisir l'affichage ;
2.  Cocher ou décocher des tags, ou changer le nom et les options. Le groupe **All Tags** permet de retrouver n'importe quel tag ;
3.  Cliquer sur la disquette.

## Supprimer un affichage

1.  Choisir l'affichage ;
2.  Cliquer sur le bouton **Supprimer** (poubelle) ;
3.  Confirmer.

## Exporter les données

1.  Choisir un affichage et une période ;
2.  Cliquer sur le bouton d'exportation, sous le nom de l'affichage ;
3.  Choisir le format :

    ![Exportation](../../assets/dataview-sur-web/dataview-export.png){ width=900 }

| Format | Contenu |
|---|---|
| **Excel (.xlsx)** | Feuilles *Données*, *Statistiques*, *Graphique* (graphique Excel), *Informations* et *Courbes*. Pour un tag de type digital, le libellé de l'état apparaît dans les données et les statistiques. |
| **CSV (.csv)** | Fichier texte : une ligne par horodate, une colonne par tag |

Le fichier est placé dans le dossier de téléchargement du navigateur.

!!! info

    L'exportation Excel est limitée à 1 000 000 de lignes. Au-delà, réduisez la période. Au-dessus de 200 000 lignes, le classeur ne contient pas de graphique.
