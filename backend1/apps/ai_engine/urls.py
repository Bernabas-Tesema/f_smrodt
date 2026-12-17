from django.urls import path
from apps.api.permissions import IsStaffRole

from .views import (
    AIOverviewView,
    TheftPredictionsListView,
    CrashPredictionsListView,
    AIPredictionDetailView,
    PredictionActionView,
    VehicleRiskDetailView,
    RiskDistributionView,
    AIPerformanceView,
    AIProviderManagementView,
    AIProviderTestConnectionView,
    AIEventInvestigationView,
    AIFleetReportView,
    VehicleDiagnoseView,
)

app_name = 'ai_engine'

urlpatterns = [
    # Overview
    path('overview/', AIOverviewView.as_view(permission_classes=[IsStaffRole]), name='ai-overview'),
    
    # Theft Detections
    path('theft-detections/', TheftPredictionsListView.as_view(permission_classes=[IsStaffRole]), name='theft-detections-list'),
    path('theft-detections/<uuid:id>/', AIPredictionDetailView.as_view(permission_classes=[IsStaffRole]), name='theft-detection-detail'),
    
    # Crash Detections
    path('crash-detections/', CrashPredictionsListView.as_view(permission_classes=[IsStaffRole]), name='crash-detections-list'),
    path('crash-detections/<uuid:id>/', AIPredictionDetailView.as_view(permission_classes=[IsStaffRole]), name='crash-detection-detail'),
    
    # Actions on predictions
    path('predictions/<uuid:pk>/<str:action>/', PredictionActionView.as_view(permission_classes=[IsStaffRole]), name='prediction-action'),
    
    # Vehicle Risk & Diagnostics
    path('vehicles/<uuid:vehicle_id>/risk/', VehicleRiskDetailView.as_view(permission_classes=[IsStaffRole]), name='vehicle-risk-detail'),
    path('vehicles/<uuid:vehicle_id>/diagnose/', VehicleDiagnoseView.as_view(permission_classes=[IsStaffRole]), name='vehicle-diagnose'),
    path('risk-distribution/', RiskDistributionView.as_view(permission_classes=[IsStaffRole]), name='risk-distribution'),
    
    # Performance & Providers
    path('performance/', AIPerformanceView.as_view(permission_classes=[IsStaffRole]), name='ai-performance'),
    path('providers/', AIProviderManagementView.as_view(permission_classes=[IsStaffRole]), name='ai-providers-list'),
    path('providers/<uuid:pk>/', AIProviderManagementView.as_view(permission_classes=[IsStaffRole]), name='ai-provider-detail'),
    path('providers/test/', AIProviderTestConnectionView.as_view(permission_classes=[IsStaffRole]), name='ai-provider-test'),
    
    # Event Investigation Assistant & Fleet Report
    path('events/<str:event_id>/analyze/', AIEventInvestigationView.as_view(permission_classes=[IsStaffRole]), name='event-analyze'),
    path('report/', AIFleetReportView.as_view(permission_classes=[IsStaffRole]), name='fleet-report'),
]
