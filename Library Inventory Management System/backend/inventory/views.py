from django.shortcuts import render
from audit.models import AuditLog
import json
# Create your views here.

from rest_framework import viewsets, status, filters
from rest_framework.views import APIView
from rest_framework.decorators import action
from rest_framework.response import Response
from rest_framework.permissions import IsAuthenticated
from django.db.models import Q
from django_filters.rest_framework import DjangoFilterBackend
from django.utils.timezone import now
from .models import Book, Category
from .serializers import BookSerializer, CategorySerializer
from .permissions import IsLibrarianOrAdmin, CanManageInventory
from audit.models import AuditLog

class CategoryViewSet(viewsets.ModelViewSet):
    queryset = Category.objects.all()
    serializer_class = CategorySerializer
    permission_classes = [IsAuthenticated, IsLibrarianOrAdmin]
    
    def get_permissions(self):
        # Allow read-only access to all authenticated users
        if self.action in ['list', 'retrieve']:
            return [IsAuthenticated()]
        return super().get_permissions()
    
    def perform_create(self, serializer):
        instance = serializer.save()
        AuditLog.objects.create(
            user=self.request.user,
            action='create',
            model_name='Category',
            object_id=str(instance.id),
            description=f'Created category: {serializer.instance.name}'
        )
    
    def perform_update(self, serializer):
        super().perform_update(serializer)
        instance = serializer.save()
        AuditLog.objects.create(
            user=self.request.user,
            action='update',
            model_name='Category',
            object_id=str(instance.id),
            description=f'Updated category: {serializer.instance.name}'
        )
    
    def perform_destroy(self, instance):
        AuditLog.objects.create(
            user=self.request.user,
            action='delete',
            model_name='Category',
            object_id=str(instance.id),
            description=f'Deleted category: {instance.name}'
        )
        super().perform_destroy(instance)

class BookViewSet(viewsets.ModelViewSet):

    queryset = Book.objects.all()
    serializer_class = BookSerializer
    permission_classes = [IsAuthenticated, CanManageInventory]
    filter_backends = [DjangoFilterBackend, filters.SearchFilter, filters.OrderingFilter]
    
    # Define search fields
    search_fields = ['title', 'author', 'isbn', 'description']
    
    # Define ordering fields
    ordering_fields = ['title', 'author', 'created_at', 'available_quantity']
    ordering = ['title']
    
    def get_queryset(self):
        queryset = super().get_queryset()
        
        # Get query parameters
        search_term = self.request.query_params.get('search', '')
        category_id = self.request.query_params.get('category')
        status_filter = self.request.query_params.get('status')
        available_only = self.request.query_params.get('available_only')
        
        # Apply search
        if search_term:
            queryset = queryset.filter(
                Q(title__icontains=search_term) |
                Q(author__icontains=search_term) |
                Q(isbn__icontains=search_term) |
                Q(description__icontains=search_term)
            )
        
        # Apply category filter
        if category_id:
            queryset = queryset.filter(category_id=category_id)
        
        # Apply status filter
        if status_filter:
            queryset = queryset.filter(status=status_filter)
        
        # Apply availability filter
        if available_only and available_only.lower() == 'true':
            queryset = queryset.filter(available_quantity__gt=0)
        
        return queryset
    
    def perform_create(self, serializer):
        book = serializer.save()
        AuditLog.objects.create(
            user=self.request.user,
            action='create',
            model_name='Book',
            object_id=str(book.id),
            description=f'Created book: {book.title}'
        )
    
    def perform_update(self, serializer):
        book = serializer.save()
        AuditLog.objects.create(
            user=self.request.user,
            action='update',
            model_name='Book',
            object_id=str(book.id),
            description=f'Updated book: {book.title}'
        )
    
    def perform_destroy(self, instance):
        AuditLog.objects.create(
            user=self.request.user,
            action='delete',
            model_name='Book',
            object_id=str(instance.id),
            description=f'Deleted book: {instance.title}'
        )
        super().perform_destroy(instance)
    
    @action(detail=True, methods=['post'])
    def checkout(self, request, pk=None):
        book = self.get_object()
        
        if book.available_quantity <= 0:
            return Response(
                {'error': 'This book is not available for checkout'},
                status=status.HTTP_400_BAD_REQUEST
            )
        
        book.available_quantity -= 1
        if book.available_quantity == 0:
            book.status = 'checked_out'
        book.save()
        
        AuditLog.objects.create(
            user=request.user,
            action='checkout',
            model_name='Book',
            object_id=str(book.id),
            description=f'Checked out: {book.title}'
        )
        
        return Response({
            'message': 'Book checked out successfully',
            'available_quantity': book.available_quantity
        })
    
    @action(detail=True, methods=['post'])
    def return_book(self, request, pk=None):
        book = self.get_object()
        
        if book.available_quantity >= book.quantity:
            return Response(
                {'error': 'All copies are already available'},
                status=status.HTTP_400_BAD_REQUEST
            )
        
        book.available_quantity += 1
        book.status = 'available'
        book.save()
        
        AuditLog.objects.create(
            user=request.user,
            action='return',
            model_name='Book',
            object_id=str(book.id),
            description=f'Returned: {book.title}'
        )
        
        return Response({
            'message': 'Book returned successfully',
            'available_quantity': book.available_quantity
        })
    
    @action(detail=False, methods=['get'])
    def advanced_search(self, request):

        queryset = self.filter_queryset(self.get_queryset())
        
        # Get additional filters
        author_filter = request.query_params.get('author')
        min_quantity = request.query_params.get('min_quantity')
        
        if author_filter:
            queryset = queryset.filter(author__icontains=author_filter)
        
        if min_quantity:
            try:
                queryset = queryset.filter(quantity__gte=int(min_quantity))
            except ValueError:
                pass
        
        # Log the search
        AuditLog.objects.create(
            user=request.user,
            action='search',
            model_name='Book',
            description=f'Advanced search performed'
        )
        
        # Paginate results
        page = self.paginate_queryset(queryset)
        if page is not None:
            serializer = self.get_serializer(page, many=True)
            return self.get_paginated_response(serializer.data)
        
        serializer = self.get_serializer(queryset, many=True)
        return Response(serializer.data)
    



class UserProfileView(APIView):
    permission_classes = [IsAuthenticated]

    def get(self, request):
        user = request.user
        return Response({'username': user.username,'email':user.email,'is_staff':user.is_staff,'is_superuser':user.is_superuser,'id':user.id})