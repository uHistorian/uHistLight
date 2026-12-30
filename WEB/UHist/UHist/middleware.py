from contextlib import contextmanager

from django.db import connection


def set_sql_user(name):
    """Store (or clear, if name is None) the application user in SQL Server's SESSION_CONTEXT."""
    with connection.cursor() as cursor:
        if connection.vendor == "postgresql":
            # same role as SESSION_CONTEXT: a setting of the database session
            cursor.execute("SELECT set_config('uhist.app_user', %s, false)", [name or ""])
            return
        if name:
            cursor.execute(
                "EXEC sp_set_session_context @key = N'app_user', @value = %s", [name]
            )
        else:
            cursor.execute("EXEC sp_set_session_context @key = N'app_user', @value = NULL")


@contextmanager
def sql_user(name):
    """Run a block of code with the given user identified on the SQL Server session."""
    set_sql_user(name)
    try:
        yield
    finally:
        try:
            set_sql_user(None)
        except Exception:
            # Never leave a connection that may still carry another user's identity
            connection.close()


class SqlSessionUserMiddleware:
    """Identify the authenticated Django user on the SQL Server session for each request."""

    def __init__(self, get_response):
        self.get_response = get_response

    def __call__(self, request):
        user = getattr(request, "user", None)
        if user is not None and user.is_authenticated:
            with sql_user(user.get_username()):
                return self.get_response(request)
        return self.get_response(request)


class UserLanguageMiddleware:
    """
    Activate the interface language for each request:
      1. the language saved in the profile of the logged-in user (SCUser.Language)
      2. else the language cookie (chosen on the login page)
      3. else settings.LANGUAGE_CODE
    Must stay after AuthenticationMiddleware (needs request.user).
    """

    def __init__(self, get_response):
        self.get_response = get_response

    def __call__(self, request):
        from django.conf import settings
        from django.utils import translation

        codes = [code for code, _name in settings.LANGUAGES]
        user = getattr(request, "user", None)
        lang = getattr(user, "Language", None) if (user is not None and user.is_authenticated) else None
        if lang not in codes:
            lang = request.COOKIES.get(settings.LANGUAGE_COOKIE_NAME)
        if lang not in codes:
            lang = settings.LANGUAGE_CODE

        translation.activate(lang)
        request.LANGUAGE_CODE = lang
        response = self.get_response(request)
        response.headers.setdefault("Content-Language", lang)
        # Keep the cookie (used on the login page) in step with the profile of a logged-in user
        if user is not None and user.is_authenticated and request.COOKIES.get(settings.LANGUAGE_COOKIE_NAME) != lang:
            response.set_cookie(settings.LANGUAGE_COOKIE_NAME, lang, max_age=365 * 24 * 3600, samesite="Lax")
        return response
