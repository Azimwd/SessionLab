import importlib
from types import SimpleNamespace
from django.apps import apps
from lab.models import EffectDefinition, EffectRoll
from lab.data.standard_effects import definitions
from lab.services.effects import roll_effect
from .test_api import world


def test_new_deck_has_clear_limits_and_replaces_every_old_title():
    from pathlib import Path
    rows = list(definitions())
    old_titles = {line.split('|', 1)[0] for line in Path(__file__).parents[1].joinpath('data/effects.txt').read_text(encoding='utf-8').splitlines()}
    assert len(rows) == 120 and len({r['title'] for r in rows}) == 120
    assert not old_titles.intersection(r['title'] for r in rows)
    for category in ('gift', 'complication', 'paradox'):
        assert sum(r['category'] == category for r in rows) == 40
    assert all(r['use_limit'] == 1 and r['duration'] and r['activation'] and r['parameters']['deck_revision'] == 3 for r in rows)
    assert all(r['mechanic_type'] == 'table' and not r['requires_approval'] for r in rows)
    forbidden = ('мастер', 'убежищ', 'npc', 'нпс', 'правду', 'сюжет', 'повеств', 'подсказ')
    assert all(not any(word in r['description'].lower() for word in forbidden) for r in rows)


def test_mechanical_upgrade_refreshes_active_cards_and_choices_but_preserves_history(world):
    from lab.services.effects import snapshot, use_effect
    from lab.models import EffectApprovalRequest
    _, _, _, campaign, char, session = world
    definition = EffectDefinition.objects.get(code='std-effect-090')
    old = snapshot(definition)
    old.update(title='Повествовательная карточка', description='Мастер расскажет правду',
               requires_approval=True, mechanic_type='narrative', parameters={'standard_index':90,'deck_revision':2})
    active = EffectRoll.objects.create(session=session, character=char, definition=definition, snapshot=old, status='pending_approval')
    approval = EffectApprovalRequest.objects.create(effect=active, description='Прежнее применение')
    used = EffectRoll.objects.create(session=session, character=char, definition=definition, snapshot=old, status='used', uses=1)
    choice = EffectRoll.objects.create(session=session, character=char, snapshot={}, choices=[old], status='rolled')
    custom = EffectDefinition.objects.create(code='custom-still', campaign=campaign, title='Моя карточка', description='Мои правила')
    custom_roll = EffectRoll.objects.create(session=session, character=char, definition=custom, snapshot=snapshot(custom))
    migration = importlib.import_module('lab.migrations.0029_mechanical_effect_deck')
    migration.replace_deck(apps, SimpleNamespace(connection=SimpleNamespace(alias='default')))
    for obj in (active, used, choice, approval, custom_roll): obj.refresh_from_db()
    assert active.status == 'active' and active.snapshot['parameters']['deck_revision'] == 3
    assert active.snapshot['mechanic_type'] == 'table' and not active.snapshot['requires_approval']
    assert approval.status == 'rejected'
    assert used.snapshot == old and used.uses == 1
    assert choice.choices[0]['parameters']['deck_revision'] == 3
    assert custom_roll.snapshot['description'] == 'Мои правила'
    # Revision 3 index 90 is a normal mechanical card, not the old exchange command.
    use_effect(active)
    assert active.status == 'used'
    migration.replace_deck(apps, SimpleNamespace(connection=SimpleNamespace(alias='default')))
    used.refresh_from_db()
    assert used.snapshot == old


def test_deck_upgrade_preserves_issued_snapshots_custom_cards_and_exclusions(world):
    _, _, _, campaign, char, session = world
    definition = EffectDefinition.objects.get(code='std-effect-001')
    definition.title, definition.description, definition.active = 'Архивное название', 'Прежние условия выдачи', False
    definition.save()
    roll = roll_effect(session, char, definition)
    custom = EffectDefinition.objects.create(code='custom-keep', campaign=campaign, title='Моя карточка', description='Мои правила')
    upgrade = importlib.import_module('lab.migrations.0028_effect_deck_revision_2')
    upgrade.replace_deck(apps, SimpleNamespace(connection=SimpleNamespace(alias='default')))
    roll.refresh_from_db()
    definition.refresh_from_db()
    custom.refresh_from_db()
    assert roll.snapshot['title'] == 'Архивное название' and roll.snapshot['description'] == 'Прежние условия выдачи'
    assert definition.title == 'Печать великана' and not definition.active
    assert custom.description == 'Мои правила'
    assert EffectRoll.objects.filter(pk=roll.pk).count() == 1
