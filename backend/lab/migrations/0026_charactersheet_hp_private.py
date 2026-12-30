from django.db import migrations, models


class Migration(migrations.Migration):
    dependencies = [('lab', '0025_dmhub_token_bindings')]

    operations = [
        migrations.AddField(
            model_name='charactersheet', name='hp_private',
            field=models.BooleanField(default=False),
        ),
    ]
