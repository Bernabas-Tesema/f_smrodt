"""JWT authentication: register, login (by email), refresh, logout, profile, passwords."""
import logging
import os
import re

import requests

from django.conf import settings
from django.contrib.auth import get_user_model
from django.contrib.auth.tokens import default_token_generator
from django.core.mail import send_mail
from django.db import transaction
from django.utils.encoding import force_bytes, force_str
from django.utils.http import urlsafe_base64_decode, urlsafe_base64_encode
from rest_framework import status
from rest_framework.permissions import AllowAny, IsAuthenticated
from rest_framework.response import Response
from rest_framework.views import APIView
from rest_framework_simplejwt.exceptions import TokenError
from rest_framework_simplejwt.tokens import RefreshToken

from apps.accounts.models import UserProfile

from .serializers import (
    ChangePasswordSerializer, LoginSerializer, PasswordResetConfirmSerializer,
    ProfileUpdateSerializer, RegisterSerializer, UserSerializer,
)
from .services import audit, get_profile

User = get_user_model()
logger = logging.getLogger('smrod.api.auth')


def token_response(user, code=status.HTTP_200_OK):
    refresh = RefreshToken.for_user(user)
    return Response({
        'access': str(refresh.access_token),
        'refresh': str(refresh),
        'user': UserSerializer(user).data,
    }, status=code)


class AuthThrottled:
    throttle_scope = 'auth'

    def get_throttles(self):
        from rest_framework.throttling import ScopedRateThrottle
        return [ScopedRateThrottle()]


class RegisterView(AuthThrottled, APIView):
    """Mobile sign-up. New accounts are vehicle owners."""

    permission_classes = [AllowAny]
    authentication_classes = []

    @transaction.atomic
    def post(self, request):
        s = RegisterSerializer(data=request.data)
        s.is_valid(raise_exception=True)
        d = s.validated_data
        user = User.objects.create_user(username=d['email'], email=d['email'], password=d['password'])
        UserProfile.objects.create(
            user=user, email=d['email'], full_name=d['full_name'].strip(),
            phone=d.get('phone', '').strip(), role='owner',
        )
        audit(request, 'USER_REGISTERED', f'User {user.email}', actor=user)
        return token_response(user, status.HTTP_201_CREATED)


def find_login_user(identifier: str):
    """Looks a user up by email, username, or phone number (any formatting)."""
    ident = identifier.strip()
    if '@' in ident:
        return User.objects.filter(email__iexact=ident).order_by('id').first() or \
            User.objects.filter(username__iexact=ident).first()
    digits = re.sub(r'\D', '', ident)
    if len(digits) >= 7:
        # Compare the last 9 digits so "0911 234 567" matches "+251 911 234 567".
        tail = digits[-9:]
        for p in UserProfile.objects.select_related('user').filter(
                user__isnull=False).exclude(phone='').only('phone', 'user').iterator():
            if re.sub(r'\D', '', p.phone).endswith(tail):
                return p.user
    return User.objects.filter(username__iexact=ident).first()


class LoginView(AuthThrottled, APIView):
    permission_classes = [AllowAny]
    authentication_classes = []

    def post(self, request):
        s = LoginSerializer(data=request.data)
        s.is_valid(raise_exception=True)
        user = find_login_user(s.validated_data['email'])
        if user is None or not user.check_password(s.validated_data['password']):
            return Response({'detail': 'Invalid email, phone or password.'},
                            status=status.HTTP_401_UNAUTHORIZED)
        if not user.is_active:
            return Response({'detail': 'This account is disabled.'},
                            status=status.HTTP_403_FORBIDDEN)
        if request.query_params.get('scope') == 'admin':
            p = get_profile(user)
            if not user.is_superuser and p.role not in UserProfile.STAFF_ROLES:
                return Response({'detail': 'This account has no admin console access.'},
                                status=status.HTTP_403_FORBIDDEN)
        from django.contrib.auth.models import update_last_login
        update_last_login(None, user)
        audit(request, 'USER_LOGIN', f'User {user.email}', actor=user)
        return token_response(user)


class GoogleLoginView(AuthThrottled, APIView):
    """Verifies a Google ID token or access token and returns JWT tokens."""

    permission_classes = [AllowAny]
    authentication_classes = []

    @transaction.atomic
    def post(self, request):
        id_token = (request.data.get('id_token') or '').strip()
        access_token = (request.data.get('access_token') or '').strip()
        if not id_token and not access_token:
            return Response({'detail': 'id_token or access_token is required.'},
                            status=status.HTTP_400_BAD_REQUEST)

        info = None
        try:
            if id_token:
                r = requests.get(
                    'https://oauth2.googleapis.com/tokeninfo',
                    params={'id_token': id_token},
                    timeout=10,
                )
                if r.status_code == 200:
                    info = r.json()
                    client_id = os.getenv('GOOGLE_OAUTH_CLIENT_ID', '').strip()
                    if client_id and info.get('aud') != client_id:
                        return Response({'detail': 'Google token audience mismatch.'},
                                        status=status.HTTP_401_UNAUTHORIZED)
            if info is None and access_token:
                r = requests.get(
                    'https://www.googleapis.com/oauth2/v3/userinfo',
                    headers={'Authorization': f'Bearer {access_token}'},
                    timeout=10,
                )
                if r.status_code == 200:
                    info = r.json()
        except requests.RequestException:
            return Response({'detail': 'Could not reach Google to verify token.'},
                            status=status.HTTP_502_BAD_GATEWAY)

        if not info or not info.get('email'):
            return Response({'detail': 'Invalid Google token.'}, status=status.HTTP_401_UNAUTHORIZED)
        if str(info.get('email_verified', '')).lower() not in ('true', '1'):
            return Response({'detail': 'Google email is not verified.'}, status=status.HTTP_401_UNAUTHORIZED)

        email = info['email'].strip().lower()
        full_name = (info.get('name') or email.split('@')[0]).strip()
        user = User.objects.filter(email__iexact=email).order_by('id').first()
        if user is None:
            user = User.objects.create_user(username=email, email=email, password=None)
            UserProfile.objects.create(
                user=user, email=email, full_name=full_name, phone='', role='owner',
            )
            audit(request, 'USER_REGISTERED', f'Google user {email}', actor=user)
        elif not user.is_active:
            return Response({'detail': 'This account is disabled.'}, status=status.HTTP_403_FORBIDDEN)
        else:
            audit(request, 'USER_LOGIN', f'Google user {email}', actor=user)

        return token_response(user)


class LogoutView(APIView):
    """Blacklists the refresh token."""

    permission_classes = [IsAuthenticated]

    def post(self, request):
        token = request.data.get('refresh')
        if token:
            try:
                RefreshToken(token).blacklist()
            except TokenError:
                pass
        return Response(status=status.HTTP_204_NO_CONTENT)


class MeView(APIView):
    permission_classes = [IsAuthenticated]

    def get(self, request):
        return Response(UserSerializer(request.user).data)

    def patch(self, request):
        s = ProfileUpdateSerializer(data=request.data)
        s.is_valid(raise_exception=True)
        p = get_profile(request.user)
        for k, v in s.validated_data.items():
            setattr(p, k, v.strip())
        p.save()
        if 'full_name' in s.validated_data or 'phone' in s.validated_data:
            request.user.vehicles.update(owner_name=p.full_name, owner_phone=p.phone)
        return Response(UserSerializer(request.user).data)


class ChangePasswordView(APIView):
    permission_classes = [IsAuthenticated]

    def post(self, request):
        s = ChangePasswordSerializer(data=request.data, context={'request': request})
        s.is_valid(raise_exception=True)
        if not request.user.check_password(s.validated_data['old_password']):
            return Response({'old_password': ['Current password is incorrect.']},
                            status=status.HTTP_400_BAD_REQUEST)
        request.user.set_password(s.validated_data['new_password'])
        request.user.save(update_fields=['password'])
        audit(request, 'PASSWORD_CHANGED', f'User {request.user.email}')
        return token_response(request.user)


class PasswordResetView(AuthThrottled, APIView):
    """Emails a reset link. Always answers 200 so emails can't be enumerated."""

    permission_classes = [AllowAny]
    authentication_classes = []

    def post(self, request):
        email = str(request.data.get('email', '')).strip().lower()
        user = User.objects.filter(email__iexact=email, is_active=True).first() if email else None
        if user is not None:
            uid = urlsafe_base64_encode(force_bytes(user.pk))
            token = default_token_generator.make_token(user)
            link = f'{settings.PASSWORD_RESET_URL}?uid={uid}&token={token}'
            try:
                send_mail(
                    'Reset your SMROD password',
                    f'Use this link to choose a new password:\n\n{link}\n\n'
                    'If you did not ask for this, you can ignore this email.',
                    settings.DEFAULT_FROM_EMAIL, [user.email], fail_silently=False,
                )
            except Exception as err:  # mail server not configured
                logger.warning('Password reset email failed for user %s: %s', user.pk, err)
        return Response({'detail': 'If an account exists for that email, a reset link was sent.'})


class PasswordResetConfirmView(AuthThrottled, APIView):
    permission_classes = [AllowAny]
    authentication_classes = []

    def post(self, request):
        s = PasswordResetConfirmSerializer(data=request.data)
        s.is_valid(raise_exception=True)
        try:
            pk = force_str(urlsafe_base64_decode(s.validated_data['uid']))
            user = User.objects.get(pk=pk)
        except (TypeError, ValueError, OverflowError, User.DoesNotExist):
            user = None
        if user is None or not default_token_generator.check_token(user, s.validated_data['token']):
            return Response({'detail': 'This reset link is invalid or has expired.'},
                            status=status.HTTP_400_BAD_REQUEST)
        user.set_password(s.validated_data['new_password'])
        user.save(update_fields=['password'])
        return Response({'detail': 'Password updated. You can sign in now.'})
