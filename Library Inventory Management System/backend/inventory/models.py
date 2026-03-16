from django.db import models
from django.contrib.auth.models import User

# Create your models here.

#categories
class Category(models.Model):
    #book categories
    name = models.CharField(max_length=80) #internet says max limit are often capped at 50 chars


    def __str__(self):
        return (self.name)
    
    class Meta:
        verbose_name_plural = "Categories"

#Books
class Book(models.Model):
    #book inventory model
    STATUS_CHOICES = [
        ('available', 'Available'),
        ('unavailable', 'Unavailable'),
        ('reserved', 'Reserved'),
        ('checked_out', 'Checked Out'),
    ]

    #basic info
    title = models.CharField(max_length=255)
    author = models.CharField(max_length=255)

    isbn = models.CharField(max_length=13, unique=True)
    category = models.ForeignKey(Category, on_delete=models.PROTECT, related_name='books')

    #inventory management
    quantity= models.IntegerField(default=1)
    available_quantity = models.IntegerField(default = 1)
    status = models.CharField(max_length=20, choices=STATUS_CHOICES, default='available')

    #additional details
    description = models.TextField(blank=True)
    #published_date=models.DateField(null=True, blank=True)


    #audit
    created_by = models.ForeignKey(User, on_delete=models.SET_NULL, null=True, related_name='created_books')
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)
    updated_by = models.ForeignKey(User, on_delete=models.SET_NULL, null=True, related_name='updated_books')

    def __str__(self):
        return f"{self.title} by {self.author}"
    
    class Meta:
        ordering = ['title']
    
    def save(self, *args, **kwargs):
        # Ensure available_quantity doesn't exceed quantity
        if self.available_quantity > self.quantity:
            self.available_quantity = self.quantity
        super().save(*args, **kwargs)