from django.shortcuts import render
from rest_framework import viewsets, permissions
from .models import AuditLog
from .serializers import AuditLogSerializer


# Create your views here.
class AuditLogViewSet(viewsets.ReadOnlyModelViewSet):
    """API endpoint for viewing audit logs"""
    queryset = AuditLog.objects.all()
    serializer_class = AuditLogSerializer
    permission_classes = [permissions.IsAdminUser]  # only admins can view
    

    
    def get_queryset(self):
        queryset = super().get_queryset()
        if not self.request.user.is_superuser:
            queryset = queryset.filter(user=self.request.user)
        return queryset