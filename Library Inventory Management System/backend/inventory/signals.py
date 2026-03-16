from django.db.models.signals import post_save, post_delete
from django.dispatch import receiver
from django.contrib.auth.models import User
from audit.models import AuditLog
from .models import Book, Category

@receiver(post_save, sender=Book)
def log_book_save(sender, instance, created, **kwargs):

    action = 'create' if created else 'update'
    
    #user who made the change
    user = instance.updated_by if hasattr(instance, 'updated_by') else None
    
    AuditLog.objects.create(
        user=user,
        action=action,
        model_name='Book',
        object_id=str(instance.id),
        description=f'{action.capitalize()}d book: {instance.title}'
    )

@receiver(post_delete, sender=Book)
def log_book_delete(sender, instance, **kwargs):
    #Log when books are deleted
    user = instance.updated_by if hasattr(instance, 'updated_by') else None
    
    AuditLog.objects.create(
        user=user,
        action='delete',
        model_name='Book',
        object_id=str(instance.id),
        description=f'Deleted book: {instance.title}'
    )

@receiver(post_save, sender=Category)
def log_category_save(sender, instance, created, **kwargs):
    #log when categories are created or updated
    action = 'create' if created else 'update'
    
    AuditLog.objects.create(
        user=None,  
        action=action,
        model_name='Category',
        object_id=str(instance.id),
        description=f'{action.capitalize()}d category: {instance.name}'
    )