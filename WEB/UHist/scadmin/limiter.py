from django_limits.limiter import Limiter
from django.contrib.auth.models import User

class SCLimiter(Limiter):
    rules = {
        User: [
            {
                'limit': 2,
                'message': "Only 20 active users allowed",
                'filterset': Q(is_active=True)
            },
        ]
    }