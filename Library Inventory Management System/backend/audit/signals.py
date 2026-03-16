from django.contrib.auth import user_logged_in, user_logged_out
from django.dispatch import receiver
from .models import AuditLog



@receiver(user_logged_in)
def log_user_login(sender, request, user, **kwargs):
    AuditLog.objects.create(user=user, action='login', model_name='User', description=f'User {user.username} logged in')

@receiver(user_logged_out)
def log_user_logout(sender, request, user, **kwargs):
    if user:  # user might be None
        AuditLog.objects.create(user=user,action='logout',model_name='User',
            description=f'User {user.username} logged out')