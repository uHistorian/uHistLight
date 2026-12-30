# Dataview on the Web

Dataview on the Web lets you view your data and get the full value from it:

- up to **8 tags** on one chart;
- current values and automatic refresh;
- saved displays that you find again at your next session;
- statistics on the period shown;
- export to Excel (.xlsx) or CSV.

A combination of tags is saved as a **display**. Tags are organized in [tag groups](../configuration/groupes-de-tags.md), which makes them easier to find.

![Dataview](../../assets-en/dataview-sur-web/dataview.png){ width=900 }

The screen has the display list (top left), the tag list (bottom left), the display and period bars, the tag values and the chart.

## Open a display

1.  Click the **Dataview** icon on the main screen;

2.  Choose a display in the list. The default period is 1 hour;

3.  Each tag of the display has a card with its description, current value and the timestamp of that value. The curve has the same color as the card.

## Choose the period

| Control | Effect |
|---|---|
| **1h, 8h, 1d, 1w, 1m** | Duration shown: 1 hour, 8 hours, 1 day, 1 week, 1 month |
| Start and **To** fields | Exact period (date and time) |
| **<** and **>** arrows | Move back or forward by one period |
| Refresh button | Read the data of the period shown again |
| Calendar button (now) | Bring the end to now, keeping the chosen duration |
| **Auto** | Refresh every 5 seconds |
| **Interpolation** | Join or not the curve where data is missing |

A long period contains more data and takes longer to display.

## Read the chart

- Hover over the curve to see the values at a given time;
- drag the mouse across the chart to **zoom**, then click the reset zoom button;
- click a tag in the legend to hide or show its curve;
- check **Multi. Y axis** to give each tag its own vertical axis;
- click the maximize button (top right of the chart) to enlarge the chart.

## Statistics

The **Statistics** tab gives, for each tag over the period shown: number of points, minimum, maximum, range, mean, median, standard deviation, first and last value, change, median interval between points and number of gaps in the data.

![Statistics](../../assets-en/dataview-sur-web/dataview-stats.png){ width=900 }

## Create a display

1.  Click the **+** button below the display list;

2.  Give the display a name and choose its options:

    - **Public**: other users see this display;
    - **Read Only**: other users cannot change or delete it;
    - **Multi. Y axis**: one vertical axis per tag;

3.  In the tag list, open a group with the **+** button and check the tags you want (8 at most);

4.  Click the **Save** button (diskette).

## Change a display

1.  Choose the display;
2.  Check or uncheck tags, or change the name and options. The **All Tags** group lets you find any tag;
3.  Click the diskette.

## Delete a display

1.  Choose the display;
2.  Click the delete button (trash can);
3.  Confirm.

## Export the data

1.  Choose a display and a period;
2.  Click the export button, below the display name;
3.  Choose the format:

    ![Export](../../assets-en/dataview-sur-web/dataview-export.png){ width=900 }

| Format | Content |
|---|---|
| **Excel (.xlsx)** | Sheets for data, statistics, a chart (native Excel chart), information and curves. For a digital tag, the state label appears in the data and statistics. |
| **CSV (.csv)** | Text file: one line per timestamp, one column per tag |

The file is saved in the browser's download folder.

!!! info

    The Excel export is limited to 1,000,000 rows. Beyond that, reduce the period. Above 200,000 rows, the workbook has no chart.
