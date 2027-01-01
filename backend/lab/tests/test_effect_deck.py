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
    assert all(r['use_limit'] == 1 and r['duration'] and r['activation'] and r['parameters']['deck_revision'] == 2 for r in rows)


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
