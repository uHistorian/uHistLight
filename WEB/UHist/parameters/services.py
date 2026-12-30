# ----------------------------------------------------------------------------
# uHistorian services (other than the interfaces) - Parameters page, section 8.
#
# The services shown are listed in /etc/uhistorian/services/uhist-services.list
# (root-owned, one unit name per line). The same file tells the root helper
# /usr/local/sbin/uhist-iface-service which services the web site may control:
# adding a service to the page needs no code change.
#
# Reading the state uses "systemctl show", which needs no root rights.
# Actions go through "sudo -n uhist-iface-service system <action> <service>".
# ----------------------------------------------------------------------------

import re
import subprocess
from datetime import datetime

from django.http import JsonResponse
from django.utils import timezone
from django.views.decorators.http import require_POST
from django.utils.translation import gettext

from .interfaces import SERVICE_HELPER, SERVICE_TIMEOUT, ServiceError, _json_error

SERVICES_LIST = '/etc/uhistorian/services/uhist-services.list'
NAME_RE = re.compile(r'^[A-Za-z0-9][A-Za-z0-9_-]{0,63}$')
ACTIONS = ('start', 'stop', 'restart', 'disable')

# systemctl show properties
PROPERTIES = ('Id', 'Description', 'LoadState', 'ActiveState', 'SubState', 'UnitFileState',
              'ActiveEnterTimestamp', 'ActiveExitTimestamp', 'ExecMainStatus', 'Result')


def listed_services():
    """Service names of the list file, in its order. [] if the file is missing."""
    try:
        with open(SERVICES_LIST, encoding='utf-8') as file:
            lines = file.readlines()
    except OSError:
        return None
    names = []
    for line in lines:
        name = line.split('#', 1)[0].strip()
        if name and NAME_RE.match(name) and name not in names:
            names.append(name)
    return names


def _timestamp(value):
    """'@1734390000' (--timestamp=unix) -> local date and time text; '' when never."""
    value = (value or '').strip()
    if not value.startswith('@'):
        return value        # never happened ('') or an older systemd text
    try:
        moment = datetime.fromtimestamp(int(value[1:]), tz=timezone.get_current_timezone())
    except (ValueError, OverflowError, OSError):
        return ''
    return moment.strftime('%Y-%m-%d %H:%M:%S')


def service_info(name):
    """State of one unit from 'systemctl show'."""
    unit = name + '.service'
    info = {'name': name, 'unit': unit, 'description': '', 'state': 'unknown', 'sub': '',
            'enabled': '', 'started': '', 'stopped': '', 'result': ''}
    try:
        result = subprocess.run(['systemctl', 'show', '--timestamp=unix',
                                 '--property=' + ','.join(PROPERTIES), unit],
                                capture_output=True, text=True, timeout=5)
    except (FileNotFoundError, subprocess.TimeoutExpired):
        return info
    values = dict(line.split('=', 1) for line in result.stdout.splitlines() if '=' in line)
    if values.get('LoadState') == 'not-found':
        info['state'] = 'not-found'
        return info
    info.update({
        'description': values.get('Description', ''),
        'state': values.get('ActiveState', 'unknown'),     # active, inactive, failed, activating...
        'sub': values.get('SubState', ''),                  # running, dead, exited...
        'enabled': values.get('UnitFileState', ''),         # enabled, disabled, static...
        'started': _timestamp(values.get('ActiveEnterTimestamp')),
        'stopped': _timestamp(values.get('ActiveExitTimestamp')),
        'result': values.get('Result', ''),                 # success, exit-code, signal...
    })
    return info


def run_system(action, name):
    command = ['sudo', '-n', SERVICE_HELPER, 'system', action, name]
    try:
        result = subprocess.run(command, capture_output=True, text=True, timeout=SERVICE_TIMEOUT)
    except FileNotFoundError:
        raise ServiceError(gettext('sudo est introuvable sur ce serveur.'))
    except subprocess.TimeoutExpired:
        raise ServiceError(gettext('Le service ne répond pas.'))
    if result.returncode != 0:
        raise ServiceError((result.stderr or result.stdout).strip()
                           or gettext('Erreur %(code)s du gestionnaire de services.') % {'code': result.returncode})


def make_views(config_access):

    @config_access
    def services_list(request):
        names = listed_services()
        if names is None:
            return _json_error(gettext('La liste des services %(file)s n\'est pas installée.')
                               % {'file': SERVICES_LIST}, status=409)
        return JsonResponse({'services': [service_info(name) for name in names]})

    @require_POST
    @config_access
    def service_action(request, name, action):
        # the helper checks the list again: the page cannot ask for another service
        names = listed_services() or []
        if action not in ACTIONS or name not in names:
            return _json_error(gettext('Action ou service inconnu.'), status=404)
        try:
            run_system(action, name)
        except ServiceError as error:
            return _json_error(error, status=500, service=service_info(name))
        return JsonResponse({'result': 'ok', 'service': service_info(name)})

    return services_list, service_action
