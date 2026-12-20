import uuid
from django.db import models


class EmergencyIncident(models.Model):
    SEVERITY_CHOICES = [
        ('high', 'High'),
        ('critical', 'Critical'),
    ]
    STATUS_CHOICES = [
        ('open', 'Open'),
        ('responding', 'Responding'),
        ('contained', 'Contained'),
        ('closed', 'Closed'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    title = models.CharField(max_length=200)
    description = models.TextField(blank=True)
    severity = models.CharField(max_length=16, choices=SEVERITY_CHOICES, default='critical')
    status = models.CharField(max_length=20, choices=STATUS_CHOICES, default='open', db_index=True)
    triggered_by = models.CharField(max_length=120)
    related_vehicle = models.ForeignKey(
        'vehicles.Vehicle',
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name='emergency_incidents',
    )
    related_security_event = models.ForeignKey(
        'security_events.SecurityIncident',
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name='emergency_incidents',
    )
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)
    closed_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        db_table = 'smrod_emergency_incidents'
        ordering = ['-created_at']

    def __str__(self):
        return f'{self.title} [{self.status}]'


class LockdownOrder(models.Model):
    ORDER_TYPE_CHOICES = [
        ('fleet_lockdown', 'Fleet Lockdown'),
        ('broadcast_siren', 'Broadcast Siren'),
        ('selective_immobilize', 'Selective Immobilize'),
    ]
    STATUS_CHOICES = [
        ('pending', 'Pending'),
        ('executing', 'Executing'),
        ('completed', 'Completed'),
        ('failed', 'Failed'),
        ('cancelled', 'Cancelled'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    emergency = models.ForeignKey(
        EmergencyIncident,
        on_delete=models.CASCADE,
        related_name='lockdown_orders',
        null=True,
        blank=True,
    )
    order_type = models.CharField(max_length=32, choices=ORDER_TYPE_CHOICES)
    status = models.CharField(max_length=20, choices=STATUS_CHOICES, default='pending', db_index=True)
    issued_by = models.CharField(max_length=120)
    target_vehicle_ids = models.JSONField(default=list, blank=True)
    result_summary = models.TextField(blank=True)
    created_at = models.DateTimeField(auto_now_add=True)
    completed_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        db_table = 'smrod_emergency_orders'
        ordering = ['-created_at']

    def __str__(self):
        return f'{self.order_type} [{self.status}]'


class EmergencyHospital(models.Model):
    """Registered hospitals, clinics, and emergency responders with phone numbers."""

    FACILITY_CHOICES = [
        ('hospital', 'Hospital'),
        ('clinic', 'Clinic'),
        ('police', 'Police Station'),
    ]

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    name = models.CharField(max_length=180)
    facility_type = models.CharField(max_length=20, choices=FACILITY_CHOICES, default='hospital', db_index=True)
    phone = models.CharField(max_length=40)
    latitude = models.FloatField()
    longitude = models.FloatField()
    address = models.CharField(max_length=255, blank=True)
    is_active = models.BooleanField(default=True, db_index=True)
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        db_table = 'smrod_emergency_hospitals'
        ordering = ['name']

    def __str__(self):
        return f'{self.name} ({self.phone})'


class PostCrashLog(models.Model):
    """Dedicated registry of crash and SOS emergency logs for admin review & PDF export."""

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    incident = models.ForeignKey(
        'security_events.SecurityIncident',
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name='post_crash_logs',
    )
    vehicle = models.ForeignKey(
        'vehicles.Vehicle',
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name='post_crash_logs',
    )
    vehicle_plate = models.CharField(max_length=32, db_index=True)
    device_serial = models.CharField(max_length=64, blank=True)
    owner_name = models.CharField(max_length=120, blank=True)
    owner_phone = models.CharField(max_length=40, blank=True)
    event_type = models.CharField(max_length=40, default='crash_detected')
    severity = models.CharField(max_length=20, default='critical')
    latitude = models.FloatField(null=True, blank=True)
    longitude = models.FloatField(null=True, blank=True)
    location_name = models.CharField(max_length=255, blank=True)
    nearest_hospital_name = models.CharField(max_length=180, blank=True)
    nearest_hospital_phone = models.CharField(max_length=40, blank=True)
    hospital_distance_km = models.FloatField(null=True, blank=True)
    call_status = models.CharField(max_length=32, default='initiated')
    sms_status = models.CharField(max_length=32, default='sent')
    sms_message = models.TextField(blank=True)
    telemetry_snapshot = models.JSONField(default=dict, blank=True)
    notes = models.TextField(blank=True)
    occurred_at = models.DateTimeField()
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        db_table = 'smrod_post_crash_logs'
        ordering = ['-occurred_at']

    def __str__(self):
        return f'{self.vehicle_plate} · {self.event_type} ({self.occurred_at:%Y-%m-%d %H:%M})'
