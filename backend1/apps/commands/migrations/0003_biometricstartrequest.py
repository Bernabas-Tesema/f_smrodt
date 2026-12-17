import uuid

import django.db.models.deletion
from django.conf import settings
from django.db import migrations, models


class Migration(migrations.Migration):

    dependencies = [
        migrations.swappable_dependency(settings.AUTH_USER_MODEL),
        ('commands', '0002_alter_remotecommandlog_command_type'),
        ('devices', '0003_vscudevice_api_key'),
        ('vehicles', '0005_vehicle_authorized_key_ids'),
    ]

    operations = [
        migrations.CreateModel(
            name='BiometricStartRequest',
            fields=[
                ('id', models.UUIDField(default=uuid.uuid4, editable=False, primary_key=True, serialize=False)),
                ('key_holder_id', models.CharField(db_index=True, max_length=120)),
                ('status', models.CharField(
                    choices=[
                        ('pending', 'Pending'),
                        ('approved', 'Approved'),
                        ('denied', 'Denied'),
                        ('expired', 'Expired'),
                    ],
                    db_index=True,
                    default='pending',
                    max_length=16,
                )),
                ('expires_at', models.DateTimeField(db_index=True)),
                ('decided_at', models.DateTimeField(blank=True, null=True)),
                ('biometric_verified_at', models.DateTimeField(blank=True, null=True)),
                ('biometric_method', models.CharField(blank=True, max_length=40)),
                ('denial_reason', models.CharField(blank=True, max_length=255)),
                ('metadata', models.JSONField(blank=True, default=dict)),
                ('created_at', models.DateTimeField(auto_now_add=True, db_index=True)),
                ('updated_at', models.DateTimeField(auto_now=True)),
                ('device', models.ForeignKey(
                    blank=True,
                    null=True,
                    on_delete=django.db.models.deletion.SET_NULL,
                    related_name='biometric_start_requests',
                    to='devices.vscudevice',
                )),
                ('owner', models.ForeignKey(
                    on_delete=django.db.models.deletion.CASCADE,
                    related_name='biometric_start_requests',
                    to=settings.AUTH_USER_MODEL,
                )),
                ('start_command', models.ForeignKey(
                    blank=True,
                    null=True,
                    on_delete=django.db.models.deletion.SET_NULL,
                    related_name='biometric_start_request',
                    to='commands.remotecommandlog',
                )),
                ('vehicle', models.ForeignKey(
                    on_delete=django.db.models.deletion.CASCADE,
                    related_name='biometric_start_requests',
                    to='vehicles.vehicle',
                )),
            ],
            options={
                'db_table': 'smrod_biometric_start_requests',
                'ordering': ['-created_at'],
            },
        ),
    ]
