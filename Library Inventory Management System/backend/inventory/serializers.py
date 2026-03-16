from rest_framework import serializers
from .models import Book, Category
from django.contrib.auth.models import User

class UserSerializer(serializers.ModelSerializer):
    #User serializer for authentication
    class Meta:
        model = User
        fields = ['id', 'username', 'email', 'is_staff', 'is_superuser']
        read_only_fields = ['is_staff', 'is_superuser']

class CategorySerializer(serializers.ModelSerializer):
    #Category serializer
    class Meta:
        model = Category
        fields = ['id', 'name']

class BookSerializer(serializers.ModelSerializer):

    category_name = serializers.CharField(source='category.name', read_only=True)
    created_by_username = serializers.CharField(source='created_by.username', read_only=True)
    
    class Meta:
        model = Book
        fields = [
            'id', 'title', 'author', 'isbn', 
            'category', 'category_name',
            'quantity', 'available_quantity', 'status',
            'description',
            'created_by', 'created_by_username', 'created_at',
            'updated_at'
        ]
        read_only_fields = ['created_by', 'created_at', 'updated_at', 'updated_by']
    
    def create(self, validated_data):

        request = self.context.get('request')
        if request and hasattr(request, 'user'):
            validated_data['created_by'] = request.user
            validated_data['updated_by'] = request.user
        return super().create(validated_data)
    
    def update(self, instance, validated_data):

        request = self.context.get('request')
        if request and hasattr(request, 'user'):
            validated_data['updated_by'] = request.user
        return super().update(instance, validated_data)