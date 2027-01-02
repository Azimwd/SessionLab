"""Freeze revision 3, including the explicitly authorized active-card replacement."""
from pathlib import Path
import sys
import pprint

root = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(root / 'backend'))
from lab.data.standard_effects import definitions

body = '''

def replace_deck(apps, schema_editor):
    alias = schema_editor.connection.alias
    Definition = apps.get_model('lab', 'EffectDefinition')
    Roll = apps.get_model('lab', 'EffectRoll')
    Approval = apps.get_model('lab', 'EffectApprovalRequest')
    Exchange = apps.get_model('lab', 'EffectExchange')
    replacements = {}
    for row in DECK:
        current = Definition.objects.using(alias).filter(code=row['code'], campaign__isnull=True)
        current.update(**{k: v for k, v in row.items() if k != 'code'})
        definition = current.first()
        if definition:
            replacements[definition.pk] = row

    def replace_snapshot(saved):
        if not isinstance(saved, dict):
            return saved
        row = replacements.get(saved.get('id'))
        if not row or saved.get('code') != row['code']:
            return saved
        # Preserve per-definition icon/animation; remove old textual rules and secrets.
        fresh = {**saved, **row, 'secret': ''}
        return fresh

    # Completed sessions and used/expired cards keep their exact historical snapshots.
    active = Roll.objects.using(alias).filter(
        session__status='active', status__in=['active', 'rolled', 'pending_approval'])
    for roll in active.iterator():
        saved = replace_snapshot(roll.snapshot)
        choices = [replace_snapshot(choice) for choice in roll.choices]
        if saved == roll.snapshot and choices == roll.choices:
            continue
        fields = ['snapshot', 'choices']
        roll.snapshot, roll.choices = saved, choices
        if roll.status == 'pending_approval' and not saved.get('requires_approval'):
            roll.status = 'active'
            fields.append('status')
            Approval.objects.using(alias).filter(effect_id=roll.pk, status='pending').update(
                status='rejected', decision_note='Карточка заменена механическим эффектом; согласование больше не требуется.')
        roll.save(using=alias, update_fields=fields)
        # Pending consent for the retired transfer cards must not move a new mechanical card.
        from django.db.models import Q
        Exchange.objects.using(alias).filter(Q(source_id=roll.pk) | Q(offered_id=roll.pk) | Q(requested_id=roll.pk),
            status__in=['pending_consent', 'pending_approval']).update(status='expired')


class Migration(migrations.Migration):
    dependencies = [('lab', '0028_effect_deck_revision_2')]
    operations = [migrations.RunPython(replace_deck, migrations.RunPython.noop)]
'''
target = root / 'backend/lab/migrations/0029_mechanical_effect_deck.py'
target.write_text('"""Mechanical standard deck; refresh active standard snapshots, retain completed history."""\n'
                  'from django.db import migrations\n\n# Frozen revision: independent of future seed data.\nDECK = '
                  + pprint.pformat(list(definitions()), width=110, sort_dicts=False) + '\n' + body, encoding='utf-8')
print(target.name)
