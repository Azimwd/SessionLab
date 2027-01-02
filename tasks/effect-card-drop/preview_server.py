"""Disposable local browser QA; never opens the project's working database."""
import os
import tempfile
from pathlib import Path

os.environ.update(
    DJANGO_SETTINGS_MODULE='config.settings', TEST_SQLITE='1', COOKIE_SECURE='0',
    FORCE_HTTPS='0', DJANGO_DEBUG='1', CSRF_TRUSTED_ORIGINS='http://127.0.0.1:5191',
)

import django
from django.conf import settings

settings.DATABASES['default']['NAME'] = str(Path(tempfile.mkdtemp(prefix='sessionlab-effect-drop-qa-')) / 'qa.sqlite3')
django.setup()

from django.core.management import call_command
from lab.models import Wallet, CharacterAbility, ActionPreference, EncounterPreset, Campaign, Character, CharacterFolder, GameSession, Membership, SceneTarget, User
from lab.services.sheets import sheet_for

call_command('migrate', verbosity=0)
master = User.objects.create_user(
    username='master@health.invalid', email='master@health.invalid',
    first_name='Мастер', password='LocalPreviewOnly2026!', account_role='dm',
)
player = User.objects.create_user(
    username='player@health.invalid', email='player@health.invalid',
    first_name='Игрок', password='LocalPreviewOnly2026!', account_role='player',
)
campaign = Campaign.objects.create(name='Город у истока', description='Тестовая кампания для проверки нового оформления.', owner=master)
Membership.objects.create(campaign=campaign, user=master, role='dm')
Membership.objects.create(campaign=campaign, user=player, role='player')
folder = CharacterFolder.objects.create(campaign=campaign, owner=master, name='Герои', visible_to_players=True)
char = Character.objects.create(
    campaign=campaign, owner=player, folder=folder, name='Мира', kind='player',
    character_class='Бард', level=5,
)
sheet = sheet_for(char)
sheet.hp_current, sheet.hp_max, sheet.hp_temp, sheet.armor_class = 42, 60, 5, 16
sheet.save()
session = GameSession.objects.create(campaign=campaign, name='Проверка выпадения карт', status='active', settings={'effect_limit': 8})
SceneTarget.objects.create(session=session, source=char, name=char.name, linked_sheet=True)
call_command('seed_initial_data', verbosity=0)
sheet.conditions = ['Концентрация']
sheet.condition_durations = {'Концентрация': 0}
sheet.concentration_pending = True
sheet.slots['1'] = {'max': 4, 'used': 1}
sheet.save()
sword = CharacterAbility.objects.create(character=char, name='Длинный клинок', kind='attack', dice='1d8')
spell = CharacterAbility.objects.create(character=char, name='Исцеляющее слово', kind='spell', level=1, dice='1d4', damage_type='healing', resolution='auto')
ActionPreference.objects.create(user=player, character=char, action=sword, shortcut=1)
ActionPreference.objects.create(user=player, character=char, action=spell, shortcut=2)
npc = Character.objects.create(campaign=campaign, owner=master, name='Дозорный', kind='npc')
sheet_for(npc)
EncounterPreset.objects.create(campaign=campaign, owner=master, name='Засада у перевала', roster=[{'source':npc.pk,'count':2,'name':npc.name,'defenses':{},'conditions':[],'visible':True,'targetable':True}])
for account in (master, player):
    Wallet.objects.create(campaign=campaign, user=account, balance=100)
for title in ('Засада у старого перевала', 'Долгая дорога через Астральное море'):
    extra = Campaign.objects.create(name=title, owner=master, description='Тестовые данные: проверка карточек и длинных названий.')
    Membership.objects.create(campaign=extra, user=master, role='dm')
    Membership.objects.create(campaign=extra, user=player, role='player')
print('Disposable effect-drop QA backend: http://127.0.0.1:8766', flush=True)
call_command('runserver', '127.0.0.1:8766', use_reloader=False)
