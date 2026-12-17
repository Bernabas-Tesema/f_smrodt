"""Role-based permissions for the SMROD API.

Roles live on `accounts.UserProfile.role`. Django superusers always pass.
  * owner                       – mobile app users, see only their own vehicle
  * viewer / support            – read-only admin console
  * operations / admin / super  – can change data and send commands
  * admin / super_admin         – can manage users
"""
from rest_framework.permissions import SAFE_METHODS, BasePermission

from apps.accounts.models import UserProfile


def role_of(user) -> str:
    if not user or not user.is_authenticated:
        return ''
    if user.is_superuser:
        return 'super_admin'
    profile = getattr(user, 'profile', None)
    if profile is None:
        return 'admin' if user.is_staff else 'owner'
    return profile.role


class IsStaffRole(BasePermission):
    """Admin console access. Writes need an operator role."""

    message = 'Admin console access requires a staff role.'

    def has_permission(self, request, view):
        role = role_of(request.user)
        if role not in UserProfile.STAFF_ROLES:
            return False
        if request.method in SAFE_METHODS:
            return True
        return role in UserProfile.OPERATOR_ROLES


class IsAdminRole(BasePermission):
    message = 'Only admins can manage users.'

    def has_permission(self, request, view):
        role = role_of(request.user)
        if role not in UserProfile.ADMIN_ROLES:
            return False
        return True


class IsOwner(BasePermission):
    """Any signed-in user can use the owner (mobile) endpoints."""

    def has_permission(self, request, view):
        return bool(request.user and request.user.is_authenticated)
