import os

from django.contrib.auth import get_user_model
from django.core.management.base import BaseCommand


class Command(BaseCommand):
    help = 'Create or update the SMROD Django admin superuser.'

    def add_arguments(self, parser):
        # Set ADMIN_EMAIL / ADMIN_PASSWORD in production; the fallbacks are for local dev.
        email = (os.getenv('ADMIN_EMAIL') or '').strip() or 'bern@gmail.com'
        password = (os.getenv('ADMIN_PASSWORD') or '').strip() or '12341234'
        parser.add_argument('--email', default=email)
        parser.add_argument('--password', default=password)
        parser.add_argument('--username', default=email)

    def handle(self, *args, **options):
        from apps.accounts.models import UserProfile

        User = get_user_model()
        email = (options['email'] or '').strip() or 'bern@gmail.com'
        username = (options['username'] or '').strip() or email
        password = (options['password'] or '').strip() or '12341234'

        user, created = User.objects.get_or_create(
            username=username,
            defaults={
                'email': email,
                'is_staff': True,
                'is_superuser': True,
            },
        )
        user.email = email
        user.is_staff = True
        user.is_superuser = True
        user.set_password(password)
        user.save()

        UserProfile.objects.update_or_create(
            user=user,
            defaults={
                'email': email,
                'full_name': 'SMROD Admin',
                'role': 'super_admin',
            },
        )

        action = 'Created' if created else 'Updated'
        self.stdout.write(self.style.SUCCESS(f'{action} admin user: {username}'))
