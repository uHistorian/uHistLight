from django.contrib.auth import update_session_auth_hash
from django.contrib.auth.decorators import login_required
from django.contrib.auth.password_validation import validate_password
from django.core.exceptions import ValidationError
from django.http import JsonResponse
from django.shortcuts import render
from django.utils.translation import gettext as _
from django.views.decorators.http import require_POST


def _error(message):
    return JsonResponse({'result': 'ERROR', 'error': 1, 'errormessage': message})


@login_required
def call_passwordform(request):
    return render(request, 'registration/change_password.html', {'ipsettings': 'test'})


@login_required
@require_POST
def change_password(request):
    """Change the Django password of the logged-in user (Django is the only identity source)."""
    psw = request.POST.get('new_password1', '')
    psw2 = request.POST.get('new_password2', '')

    if not psw or psw != psw2:
        return _error(_("Les mots de passe ne sont pas identiques."))

    user = request.user
    try:
        validate_password(psw, user)
    except ValidationError as e:
        return _error(' '.join(e.messages))

    user.set_password(psw)
    user.save()
    update_session_auth_hash(request, user)

    return JsonResponse({'result': 'ok', 'error': 0, 'errormessage': ''})


@require_POST
def set_language(request):
    """
    Change the interface language. A logged-in user: saved in the profile (SCUser.Language).
    Always: kept in the language cookie, which is used on the login page.
    """
    from django.conf import settings
    from django.http import HttpResponseRedirect
    from django.utils.http import url_has_allowed_host_and_scheme
    from .models import SCUser

    lang = request.POST.get('language', '')
    if lang not in [code for code, _name in settings.LANGUAGES]:
        lang = settings.LANGUAGE_CODE

    if request.user.is_authenticated:
        SCUser.objects.filter(pk=request.user.pk).update(Language=lang)

    next_url = request.POST.get('next', '')
    if not url_has_allowed_host_and_scheme(next_url, allowed_hosts={request.get_host()},
                                           require_https=request.is_secure()):
        next_url = '/'
    response = HttpResponseRedirect(next_url)
    response.set_cookie(settings.LANGUAGE_COOKIE_NAME, lang, max_age=365 * 24 * 3600, samesite='Lax')
    return response
