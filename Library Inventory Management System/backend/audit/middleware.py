import json
from .models import AuditLog


class AuditMiddleware:
    def __init__(self, get_response):
        self.get_response = get_response
    

    def __call__(self, request):
        response = self.get_response(request)
        


        # Log specific actions
        if request.user.is_authenticated and request.method in ['POST', 'PUT', 'DELETE']:
            AuditLog.objects.create(
                user=request.user,

                action='create' if request.method == 'POST' else 'update' if request.method == 'PUT' else 'delete',
                model_name='Unknown',  # Extract from URL
                description=f"{request.method} request to {request.path}",
                ip_address=request.META.get('REMOTE_ADDR'),
                user_agent=request.META.get('HTTP_USER_AGENT', '')
            )
            
        return response