from rest_framework import permissions

class IsLibrarianOrAdmin(permissions.BasePermission):
    """
    Permission check for librarian or admin users.
    Librarians are users with is_staff = True.
    """
    def has_permission(self, request, view):
        # allow read-only access to all authenticated users
        if request.method in permissions.SAFE_METHODS:
            return True
        
        # only staff users (librarians) can write
        return request.user.is_authenticated and request.user.is_staff

class IsAdminOnly(permissions.BasePermission):
    #admin only
    def has_permission(self, request, view):
        return request.user.is_authenticated and request.user.is_superuser

class CanManageInventory(permissions.BasePermission):
    """
    Custom permission for inventory management.
    Allows librarians to manage books, but students can only view.
    """
    def has_permission(self, request, view):
        if request.method in ['GET', 'HEAD', 'OPTIONS']:
            return request.user.is_authenticated
        
        # POST, PUT, PATCH, DELETE require staff permission
        return request.user.is_authenticated and request.user.is_staff