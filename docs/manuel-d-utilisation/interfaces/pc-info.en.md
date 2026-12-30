# PC Info interface

Every 60 seconds, PC Info measures the state of the computer or Raspberry Pi running uHistorian. It helps you see a full disk or an overloaded machine coming.

| Tag | Measurement |
|---|---|
| `UH:UTIL:pctCPU.pv` | Processor use (%) |
| `UH:UTIL:pctRAM.pv` | Memory use (%) |
| `UH:UTIL:DISKUtilisation.pv` | Disk space used |
| `UH:UTIL:DISKTotal.pv` | Disk size |
| `UH:DISKFree.pv` | Free disk space |
| `UH:UTIL:DISKPctUtilisation.pv` | Percentage of disk used (calculated tag) |

View these tags with [Dataview](../visualisation/dataview-sur-web.md) like any other. You can attach a [notification](../configuration/notifications-et-gestion-des-evenements.md) to them, for example when the disk exceeds 85%. The service is controlled on the [Settings](../configuration/parametres-generaux.md) page, section Services uHistorian.
