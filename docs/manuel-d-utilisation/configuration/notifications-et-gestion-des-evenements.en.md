# Notifications and event management

A notification warns you when the value of one or more tags (measured, calculated or external) meets conditions: for example, a greenhouse above 30 °C or a tank that is almost empty.

Each trigger creates an **event**, which you can browse with [Event Viewer](../visualisation/eventview.md). You can also create a notification without recipients, only to record events.

![Notification and its contacts](../../assets-en/notifications-et-gestion-des-evenements/notification.png){ width=900 }

Alerts can be sent by **email**, **Telegram** and **Pushover** (phone notification).

## Prepare the sending

1.  Configure the mail server: [Settings](parametres-generaux.md), section **Email**;
2.  Create the recipients: section **Contacts**;
3.  For Telegram or Pushover, save the token on the server (see [Telegram and Pushover](parametres-generaux.md#telegram-and-pushover)).

## Add a notification

1.  Click the **+** button at the bottom of the list;
2.  Enter the name and save (diskette);
3.  Fill in the parameters, then **always save**.

| Field | Description |
|---|---|
| Name, Description | Identification of the notification |
| Priority | URGENT, MODERATE or LOW; sets how insistent the phone alert is |
| Active | The notification is monitored only if this box is checked |
| Frequency, Unit | Interval between checks (seconds, minutes, hours or days) |
| Resend | Send the alert again at each check while the conditions are met |
| Delay | Wait in seconds before triggering: conditions are checked again at the end of the delay |
| Object | Email subject and alert title |
| Message | Email text |
| SMS Topic | Text of the alert sent to the phone |
| Run at start, Run at end | Python function of `BIN/Lib/NotifLib.py` run at the start and end of the event |
| Event type | Classifies the event for searches |
| Other ID | Free identifier (for example an equipment number) copied to the event |
| Notes | Free notes |

When the conditions are no longer met, the event is closed and a back-to-normal message is sent to the recipients.

## Add recipients

1.  Choose a contact in the contact list;
2.  Click the **+** button next to the list;
3.  Repeat as needed. The trash can on a line removes the recipient.

## Add conditions

1.  Click the **+** button to the right of the notification name, in the list;

2.  A condition is created under the notification:

    ![Condition](../../assets-en/notifications-et-gestion-des-evenements/condition.png){ width=900 }

3.  Enter:

    - the name of the condition;
    - the **Tag** monitored;
    - the comparison operator: `>=`, `<=`, `>`, `<`, `!=` or `==`;
    - the value;
    - the next operator, to chain the following condition: `AND` (both must be true) or `OR` (either one);
    - a note, if needed;

4.  Save the condition.

!!! warning

    The **last** condition must have an **empty** next operator. Avoid putting too many conditions in one notification: create another one instead.

## Activate the notification

Check **Active** and save. The bell of the notification turns green in the list.

## Change or delete

- Choose the notification or condition, make the changes and save;
- to remove a condition or a notification, click the trash can of its panel and confirm.

## Priority of phone alerts

| Priority | Pushover | Telegram |
|---|---|---|
| URGENT | Emergency: repeated until acknowledged | With sound |
| MODERATE | High, once | With sound |
| LOW | Normal | Silent |

Back-to-normal messages are sent with normal priority (Pushover) and without sound (Telegram).
