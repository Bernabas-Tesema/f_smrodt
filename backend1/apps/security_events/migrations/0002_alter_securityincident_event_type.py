from django.db import migrations, models


class Migration(migrations.Migration):

    dependencies = [
        ('security_events', '0001_initial'),
    ]

    operations = [
        migrations.AlterField(
            model_name='securityincident',
            name='event_type',
            field=models.CharField(
                choices=[
                    ('unauthorized_movement', 'Unauthorized Movement'),
                    ('tampering', 'Tampering'),
                    ('power_loss', 'Power Loss'),
                    ('crash_detected', 'Crash Detected'),
                    ('geofence_breach', 'Geofence Breach'),
                    ('device_offline', 'Device Offline'),
                    ('sos_emergency', 'SOS Emergency'),
                    ('unauthorized_start', 'Unauthorized Start Attempt'),
                    ('biometric_start_denied', 'Biometric Start Denied'),
                ],
                db_index=True,
                max_length=40,
            ),
        ),
    ]
