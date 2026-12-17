from django.db import migrations, models


class Migration(migrations.Migration):

    dependencies = [
        ('vehicles', '0004_vehicle_cabin_temp_c_vehicle_engine_running_and_more'),
    ]

    operations = [
        migrations.AddField(
            model_name='vehicle',
            name='authorized_key_ids',
            field=models.JSONField(blank=True, default=list),
        ),
    ]
