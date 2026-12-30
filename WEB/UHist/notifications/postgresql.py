#################################################################################
#
#   uHistorian: queries of the Notifications page when the database is PostgreSQL
#
#   Title:  postgresql.py
#   By:     M.Daigle
#   Date:   26DEC2026
#
##################################################################################
import json

from UHist.pgjson import json_rows

# the button added after the name of a notification (same HTML as with SQL Server)
ADD_BEFORE = """<div class='pull-right btn-group btn-group-sm'>
    <button class='btn btn-default' onclick='AddCondition("""
ADD_AFTER = """)'>
        <i class='glyphicon glyphicon-plus'></i>
    </button>
</div>"""


def tree():
    """The JSON text of the tree: notifications, each with its conditions."""
    conditions = {}
    for row in json_rows("select recordid, conditionid, notificationid, 'icon condition', 'Condition', "
                         "conditionname from notificationcondition order by notificationid, conditionid",
                         ('elementid', 'conditionid', 'notificationid', 'icon', 'type', 'text')):
        conditions.setdefault(row['notificationid'], []).append(row)

    rows = json_rows("select notificationid, case when active = 1 then 'icon notif_green' else 'icon notification' end, "
                     "notificationid, 'Notification', "
                     "notificationname || %s || notificationid || %s "
                     "from notification order by notificationid",
                     ('elementid', 'icon', 'notificationid', 'type', 'text'), (ADD_BEFORE, ADD_AFTER))
    for row in rows:
        if row['notificationid'] in conditions:
            row['nodes'] = conditions[row['notificationid']]
    return json.dumps(rows) if rows else None


def contacts():
    return json_rows('select contactid, contactname from contact order by contactid',
                     ('ContactID', 'ContactName'))


def notification_contacts(notification_id):
    return json_rows('select n.notificationid, c.contactid, c.contactname, c.contactemail, c.contactsms '
                     'from notificationcontact n join contact c on c.contactid = n.contactid '
                     'where n.notificationid = %s order by c.contactid',
                     ('NotificationID', 'ContactID', 'ContactName', 'ContactEmail', 'ContactSMS'),
                     (notification_id,))
