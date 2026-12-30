# Tags

A tag is the entity that holds the data collected by uHistorian, as time series. Each tag has a unique name that tells which data it contains. Values are archived in the database and can span several years. View them with [Dataview](../visualisation/dataview-sur-web.md).

The **Data Source** of a tag says where its values come from:

| Data Source | Origin of the values |
|---|---|
| NotAssigned | Tag not in use yet |
| Calculation | Calculated from other tags by a formula or a Python function |
| External | Supplied by another source |
| Totalizer | Total of another tag (for example a volume from a flow rate) |
| MQTT | Received by the [MQTT interface](../interfaces/mqtt.md) |
| OpenWeather | Read by the [OpenWeather interface](../interfaces/openweather.md) |

The data is used to follow operations, for analysis and for [notifications](notifications-et-gestion-des-evenements.md).

![Tag list and configuration](../../assets-en/tags/tag-general.png){ width=900 }

The tag list is on the left, and the configuration of the selected tag on the right, spread over five tabs.

## Add a tag

1.  Click the **+** button below the list;
2.  Fill in the fields of the tabs;
3.  Click the diskette to save.

!!! info

    The maximum number of tags is shown on the [Settings](parametres-generaux.md) page, section Site.

## General tab

| Field | Description |
|---|---|
| Tag Name | Unique name. Follow a convention, for example ***Prefix:Location:Measure.Suffix*** (e.g. `DEMO:SerreNord:Temperature.pv`). The prefix identifies the company or site; the suffix, the kind of tag (`pv` for a measured value, `cv` for a calculated value). |
| Tag ID | Number assigned by the system |
| Description | Description of the tag |
| Data Type | Decimal number (FLOAT32) or digital value |
| Digital Set | For a digital tag: the list of states (see [Settings](parametres-generaux.md), Digital State) |
| Unit | Unit of measure |
| Digits | Number of decimals |
| Data Source | Source of the values (table above) |
| Step Change | Checked: the chart is drawn as steps; otherwise as ramps |
| Instrument Tag | Identifier used by some interfaces |
| Short desc. | Short description |
| Scan | **On**: values are collected and archived; **Off**: collection is stopped |
| Notes | Free notes |

## Signal tab

This tab applies to tags linked to a sensor. Some sensors give an electrical signal (for example 0-5 V or 4-20 mA) that must be converted into a physical value.

![Signal tab](../../assets-en/tags/tag-signal.png){ width=900 }

1.  Choose the sensor in the sensor name list (sensors are defined on the [Devices](devices.md) page);

2.  Enter the signal parameters:

    - **Zero**: the lowest value;
    - **Span**: the range of the scale;
    - **Typical**: a usual value;
    - signal unit: the unit of the raw signal;

3.  If needed, enter the low-low, low, high and high-high limits;

4.  Enter the signal-to-value equation. The variable `SignalVal` is the signal received. If the field is empty, the signal is copied as is.

    Example, a 4 to 20 mA signal for a pressure from 0 to 100 kPa: `(SignalVal - 4) * 100 / 16`

5.  Click **Test**: the equation is computed with the **Typical** value and the result appears in the test value field.

!!! info

    The equation accepts numbers, operators, mathematical functions (`sqrt`, `log`, `abs`, `min`, `max`, `round`, etc.) and the constants `pi` and `e`. No other instruction is allowed.

## Archive tab

These parameters decide when a value is added to the archive.

![Archive tab](../../assets-en/tags/tag-archive.png){ width=900 }

- **Minimum archive frequency (sec)**: a value is archived at least at this interval.
- **Deadband**: between two periodic archives, a value is also archived if it differs from the last archived value by more than the deadband. For example, with a last value of 147.2 and a deadband of 7.2, it takes more than 154.4 or less than 140.0.
- **Deadband percent**: deadband as a percentage of the scale (0 to 100), enabled with the checkbox. **Zero** and **Span** must be filled in.

## Calculation tab

For a tag whose source is *Calculation*.

![Calculation tab](../../assets-en/tags/tag-calc.png){ width=900 }

The formula may contain operators (+ - \* /), mathematical functions, functions of the calculation library and other tags, written between two `#` signs.

The **Test** button computes the formula. The calculation engine evaluates calculated tags every second; values are archived according to the Archive tab.

### Equation editor

The **Equation Editor** button shows three lists: mathematical functions, calculation library and tags. Double-click an item to add it to the equation; then replace the function parameters with the right values.

![Equation editor](../../assets-en/tags/tag-equation-editor.png){ width=900 }

!!! info

    You can add Python functions in the `BIN/Lib/CalcLib.py` file of the installation folder (`/UHist/BIN/Lib` on a computer). Then restart the calculation service. A uHistorian update replaces the programs: keep a copy of your functions.

## Totalizer tab

A totalizer adds up the values of another tag over time. For example, from a flow rate in litres per minute, it computes the number of litres per day.

![Totalizer tab](../../assets-en/tags/tag-totalizer.png){ width=900 }

1.  Create a tag and set its source to **Totalizer**;
2.  In the **Totalizer** tab, choose:
    - the **Source Tag**;
    - the **reset**: None, Daily, Monthly or Annual;
    - the **time unit** of the source tag: Second, Minute, Hour or Day (Minute for a flow in L/min);
    - optional: the **Start Date**;
3.  If needed, correct the total with **New Value** and **Update**;
4.  Save.

!!! info

    Daily totals and totals without reset are updated every 30 seconds. Monthly and annual totals are updated once a day, at 23:58.

## Change a tag

1.  Choose the tag in the list;
2.  Make the changes in the tabs;
3.  Click the diskette.

## Stop collection

For a sensor under repair or a seasonal shutdown, choose the tag, set **Scan** to **Off** in the General tab, then save. Data already recorded is kept.

## Delete a tag

1.  Choose the tag;
2.  Click the trash can;
3.  Confirm, or close the window to cancel.

!!! warning

    A deleted tag disappears from lists, groups and charts. To stop collecting while keeping the history available, set the tag to **Scan Off** instead.

## Search for a tag

Type characters in the **Search** box: the list shows the tags whose name or description contains them.
