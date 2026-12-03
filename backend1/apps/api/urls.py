from django.urls import include, path
from rest_framework.routers import DefaultRouter
from rest_framework_simplejwt.views import TokenRefreshView

from . import views_admin as admin
from . import views_auth as auth
from . import views_device as device
from . import views_owner as owner

app_name = 'api'

router = DefaultRouter()
router.register('vehicles', admin.VehicleViewSet, basename='admin-vehicles')
router.register('devices', admin.DeviceViewSet, basename='admin-devices')
router.register('incidents', admin.IncidentViewSet, basename='admin-incidents')
router.register('commands', admin.CommandViewSet, basename='admin-commands')
router.register('geofences', admin.GeofenceViewSet, basename='admin-geofences')
router.register('users', admin.UserViewSet, basename='admin-users')
router.register('audit-logs', admin.AuditViewSet, basename='admin-audit')

urlpatterns = [
    # Auth
    path('auth/register/', auth.RegisterView.as_view(), name='register'),
    path('auth/login/', auth.LoginView.as_view(), name='login'),
    path('auth/refresh/', TokenRefreshView.as_view(), name='refresh'),
    path('auth/logout/', auth.LogoutView.as_view(), name='logout'),
    path('auth/me/', auth.MeView.as_view(), name='me'),
    path('auth/change-password/', auth.ChangePasswordView.as_view(), name='change-password'),
    path('auth/password-reset/', auth.PasswordResetView.as_view(), name='password-reset'),
    path('auth/password-reset/confirm/', auth.PasswordResetConfirmView.as_view(),
         name='password-reset-confirm'),

    # Owner (mobile app)
    path('me/vehicle/', owner.MyVehicleView.as_view(), name='my-vehicle'),
    path('me/vehicle/pair/', owner.PairDeviceView.as_view(), name='pair'),
    path('me/devices/lookup/', owner.DeviceLookupView.as_view(), name='device-lookup'),
    path('me/live/', owner.LiveView.as_view(), name='live'),
    path('me/summary/', owner.ProfileSummaryView.as_view(), name='summary'),
    path('me/events/', owner.MyEventsView.as_view(), name='my-events'),
    path('me/events/read-all/', owner.MarkAllReadView.as_view(), name='my-events-read'),
    path('me/events/<uuid:pk>/', owner.MyEventDetailView.as_view(), name='my-event'),
    path('me/events/<uuid:pk>/analyze/', owner.AnalyzeEventView.as_view(), name='my-event-analyze'),
    path('me/sos/', owner.SosView.as_view(), name='sos'),
    path('me/commands/', owner.MyCommandsView.as_view(), name='my-commands'),
    path('me/geofences/', owner.MyGeofencesView.as_view(), name='my-geofences'),
    path('me/geofences/<uuid:pk>/', owner.MyGeofenceDetailView.as_view(), name='my-geofence'),
    path('me/risk/', owner.MyRiskView.as_view(), name='my-risk'),

    # Admin console
    path('admin/dashboard/', admin.DashboardView.as_view(), name='dashboard'),
    path('admin/', include(router.urls)),

    # VSCU-100 device API
    path('device/telemetry/', device.TelemetryView.as_view(), name='device-telemetry'),
    path('device/events/', device.DeviceEventView.as_view(), name='device-events'),
    path('device/commands/', device.CommandPollView.as_view(), name='device-commands'),
    path('device/commands/<uuid:pk>/ack/', device.CommandAckView.as_view(), name='device-ack'),
]
