# Interface PC Info

PC Info mesure toutes les 60 secondes l'état de l'ordinateur ou du Raspberry Pi où roule uHistorian. Elle aide à voir venir un disque plein ou une machine surchargée.

| Tag | Mesure |
|---|---|
| `UH:UTIL:pctCPU.pv` | Utilisation du processeur (%) |
| `UH:UTIL:pctRAM.pv` | Utilisation de la mémoire (%) |
| `UH:UTIL:DISKUtilisation.pv` | Espace disque utilisé |
| `UH:UTIL:DISKTotal.pv` | Taille du disque |
| `UH:DISKFree.pv` | Espace disque libre |
| `UH:UTIL:DISKPctUtilisation.pv` | Pourcentage du disque utilisé (tag calculé) |

Ces tags se visualisent avec [Dataview](../visualisation/dataview-sur-web.md) comme les autres. On peut leur associer une [notification](../configuration/notifications-et-gestion-des-evenements.md), par exemple quand le disque dépasse 85 %. Le service se contrôle à la page [Paramètres](../configuration/parametres-generaux.md), section Services uHistorian.
