from unittest.mock import patch

import pytest
from rest_framework.test import APIClient

from lab.models import Campaign, CharacterAbility, DMHubBridge, DMHubSheetAccess, Membership, RoomEvent
from lab.services.sheets import event
from .test_api import client, post, scoped, world


def test_dmhub_bridge_only_public_scoped_saved_events(world):
    dm, player, outsider, campaign, character, session = world
    config = scoped('/api/dm/integrations/dmhub/', campaign)
    assert client(player).get(config).status_code == 403
    assert post(client(player), config, {'action': 'rotate'}).status_code == 403
    result = post(client(dm), config, {'action': 'rotate'})
    assert result.status_code == 200
    token = result.json()['data']['token']
    assert len(token) >= 32
    assert token not in str(DMHubBridge.objects.get(campaign=campaign).__dict__)
    assert token not in str(client(dm).get(config).json())

    feed = '/api/integrations/dmhub/events/'
    outsider_client = APIClient()
    assert outsider_client.get(feed + '?cursor=0').status_code == 401
    assert outsider_client.get(feed + '?cursor=0', HTTP_AUTHORIZATION='Bearer incorrect').status_code == 401
    consumer = APIClient(HTTP_AUTHORIZATION='Bearer ' + token)
    assert consumer.get(feed + '?cursor=latest').json()['data'] == {'events': [], 'cursor': 0}
    other = Campaign.objects.create(name='Other', owner=dm)
    Membership.objects.create(campaign=other, user=dm, role='dm')
    other_session = other.sessions.create(name='Other', status='active')
    event(other, other_session, dm, None, 'roll', {'label': 'Other', 'roll': {'total': 100}})
    first = event(campaign, session, player, character, 'ability', {
        'label': 'Огненный шар', 'kind': 'spell', 'slot_level': 4,
        'damage': {'total': 29}, 'save': {'ability': 'dex', 'dc': 15,
                                        'failed_damage': 29, 'success_damage': 14},
    })
    event(campaign, session, dm, None, 'roll', {'label': 'Секрет', 'roll': {'total': 20}}, 'dm')
    second = event(campaign, session, player, character, 'roll', {
        'label': 'Восприятие', 'roll': {'total': 18, 'formula': '1d20+3'}
    })
    description = 'Дубинка становится живым деревом. ' + 'Его ветви удерживают врагов. ' * 18
    third = event(campaign, session, player, character, 'ability', {
        'label': 'Пробуждение дерева', 'description': description,
    })
    batch = consumer.get(feed + '?cursor=0').json()['data']
    assert [e['id'] for e in batch['events']] == [first.pk, second.pk, third.pk]
    assert 'Огненный шар' in batch['events'][0]['text']
    assert 'СЛ 15' in batch['events'][0]['text']
    assert 'провал 29, успех 14' in batch['events'][0]['text']
    assert batch['events'][0]['title'] == 'Огненный шар'
    assert batch['events'][0]['actor'] == character.name
    assert batch['events'][0]['summary'].startswith('Ячейка 4 · ')
    assert batch['events'][0]['display'] == {
        'primary': {'label': 'Урон', 'value': 29},
        'secondary': {'label': 'СЛ спасброска', 'value': 15},
        'detail': 'Ячейка 4 · Провал 29 · успех 14',
    }
    assert batch['events'][1]['summary'] == '18 (1d20+3)'
    assert batch['events'][1]['display'] == {
        'primary': {'label': 'Бросок', 'value': 18},
        'secondary': None, 'detail': '1d20+3',
    }
    assert len(batch['events'][2]['summary']) < len(description)
    assert batch['events'][2]['display']['description'] == description.strip()
    assert 'Секрет' not in str(batch)
    assert consumer.get(feed + '?cursor=' + str(batch['cursor'])).json()['data']['events'] == []
    assert consumer.get(feed + '?cursor=-1').status_code == 400
    rotated = post(client(dm), config, {'action': 'rotate'}).json()['data']['token']
    assert rotated != token
    assert consumer.get(feed + '?cursor=0').status_code == 401
    assert APIClient(HTTP_AUTHORIZATION='Bearer ' + rotated).get(feed + '?cursor=0').status_code == 200
    assert post(client(dm), config, {'action': 'revoke'}).status_code == 200
    assert APIClient(HTTP_AUTHORIZATION='Bearer ' + rotated).get(feed + '?cursor=0').status_code == 401


def test_lua_chat_message_is_code_safe():
    import importlib.util
    from pathlib import Path
    script = Path(__file__).resolve().parents[3] / 'scripts' / 'dmhub_bridge.py'
    spec = importlib.util.spec_from_file_location('sessionlab_dmhub_bridge', script)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    code = module.chat_lua('Маг "); os.execute("bad")')
    assert code.startswith('chat.Send(string.char(')
    assert 'os.execute' not in code
    assert 'bad' not in code


def test_bridge_updates_attack_card_with_per_hit_damage(world):
    from .test_attack_effects import apply, attack, cast, effect
    from .test_scene import targets
    from .test_dmhub_dice import personal

    dm, player, _, campaign, _, _ = world
    _, rows = targets(world, {'radiant': 'resistance'})
    target = rows[0]['id']
    strike = attack(world, [
        effect(name='Удар Суда', dice='8'),
        effect(id='seal', name='Печать', dice='3', frequency='action', damage_type='necrotic',
               target_required=True, advantage_first=True),
    ], count=3, dice='7')
    token = post(client(dm), scoped('/api/dm/integrations/dmhub/', campaign), {'action': 'rotate'}).json()['data']['token']
    consumer = APIClient(HTTP_AUTHORIZATION='Bearer ' + token)
    feeds = [(consumer, '/api/integrations/dmhub/events/'),
             (personal(player, campaign), '/api/integrations/dmhub/dice/events/')]
    with patch('lab.services.dice.secrets.randbelow', return_value=10):
        saved = cast(world, strike, {'effect_target': target})
    for api, path in feeds:
        card = api.get(f'{path}?cursor=0').json()['data']['events'][-1]['card']
        assert 'Печать: преимущество' in card['rows'][0]['detail']
        assert any(row['label'] == 'Удар Суда · 2' and 'Возможный эффект' in row['detail']
                   for row in card['rows'])

    missed = post(client(player), scoped('/api/scene/damage/', campaign), {
        'source_event': saved['id'], 'part_index': 0, 'targets': [target],
        'outcomes': {str(target): {'hit': False}},
    })
    assert missed.status_code == 200, missed.json()
    assert apply(world, saved, target, 1).status_code == 200
    assert apply(world, saved, target, 2).status_code == 200
    for api, path in feeds:
        updates = api.get(f'{path}?cursor={saved["id"]}').json()['data']['events']
        assert len(updates) == 3 and all(row['card_of'] == saved['id'] for row in updates)
        card = updates[-1]['card']
        assert card['damage_resolved'] is True
        result = {row['label']: row for row in card['rows']}
        miss = card['rows'][0]
        assert miss['label'].endswith(' · 1 · Промах')
        assert miss['tone'] == 'miss' and miss['value'] == saved['payload']['parts'][0]['roll']['total']
        assert '[11, 11]' in miss['detail']
        assert not any(row['label'].endswith(' · 1') for row in card['rows'])
        assert 'промах' in updates[-1]['summary'] and 'результат 7' not in updates[-1]['summary']
        assert result['Бросок основного урона · 2']['value'] == 7
        assert 'Основной урон · 2' not in result
        assert result['Удар Суда · 2']['value'] == 4
        assert result['Печать · 2']['value'] == 3
        assert result['Применённый урон · 2']['value'] == 14
        assert 'Применённый урон · 3' not in result
        assert result['Бросок основного урона · 3']['value'] == 7
        assert 'Печать · 3' not in result and result['Всего применено урона']['value'] == 21
        assert not any(name in str(card) for name in ('hp_before', 'hp_after', 'armor_class'))


@pytest.mark.parametrize('resolution,chosen,mode,missed,expected', [
    ('attack', 20, 'normal', False, 'critical'),
    ('attack', 20, 'advantage', False, 'critical'),
    ('attack', 8, 'disadvantage', False, 'roll'),
    ('attack', 19, 'normal', False, 'roll'),
    ('attack', 20, 'normal', True, 'miss'),
    ('check', 20, 'normal', False, 'roll'),
])
def test_attack_card_highlights_only_critical_attacks(resolution, chosen, mode, missed, expected):
    from types import SimpleNamespace
    from lab.api.dmhub_cards import result_card

    part = {'roll': {'formula': '1d20+9', 'chosen': chosen, 'values': [20, 8],
                     'mode': mode, 'modifier': 9, 'total': chosen + 9},
            'damage': {'formula': '1d8', 'total': 7}}
    event = SimpleNamespace(kind='ability', visibility='public', created_at=None,
                            payload={'resolution': resolution, **part})
    outcomes = {0: {'hit': False, 'final_damage': 0}} if missed else None
    for payload in (event.payload, {'resolution': resolution, 'parts': [part, part]}):
        event.payload = payload
        rows = result_card(event, outcomes)['rows']
        assert rows[0]['tone'] == expected
        assert rows[0]['value'] == chosen + 9
        assert '[20, 8]' in rows[0]['detail']
        if not missed:
            assert rows[1]['tone'] == 'damage' and rows[1]['value'] == 7


def test_attack_card_preserves_damage_increase_and_defense():
    from types import SimpleNamespace
    from lab.api.dmhub_cards import result_card

    event = SimpleNamespace(kind='ability', visibility='public', created_at=None,
                            payload={'resolution': 'attack', 'damage': {'total': 10}})
    increase = {'name': 'Повышение основного урона', 'base_damage': 3, 'final_damage': 3}
    base = {'name': 'Основной урон', 'base_damage': 10, 'defense': 'normal', 'final_damage': 10}
    resolution = {'hit': True, 'components': [base, increase], 'final_damage': 13}
    rows = result_card(event, {0: resolution})['rows']
    assert [(row['label'], row['value']) for row in rows] == [
        ('Бросок основного урона', 10), ('Повышение основного урона', 3), ('Применённый урон', 13),
    ]
    base.update(defense='resistance', final_damage=5)
    resolution['final_damage'] = 8
    rows = result_card(event, {0: resolution})['rows']
    assert [(row['label'], row['value']) for row in rows] == [
        ('Бросок основного урона', 10), ('Основной урон', 5),
        ('Повышение основного урона', 3), ('Применённый урон', 8),
    ]
    assert 'сопротивление' in rows[1]['detail']


@pytest.mark.parametrize('count', [1, 2])
def test_bridge_all_misses_only_show_the_attack_rolls(count):
    from types import SimpleNamespace
    from lab.api.dmhub import _line

    part = {
        'roll': {'formula': '1d20+5', 'total': 17, 'values': [12, 10], 'chosen': 12,
                 'mode': 'advantage', 'modifier': 5},
        'damage': {'total': 99},
        'effects': [{'id': 'judgment_strike', 'name': 'Удар Суда', 'roll': {'total': 9}}],
    }
    payload = part if count == 1 else {'parts': [part] * count, 'total_damage': 99 * count}
    event = SimpleNamespace(pk=1, session_id=1, kind='ability', visibility='public', created_at=None,
                            payload={**payload, 'resolution': 'attack'})
    line = _line(event, {index: {'hit': False, 'final_damage': 0} for index in range(count)})
    assert len(line['card']['rows']) == count
    assert all(row['tone'] == 'miss' and row['value'] == 17 and '[12, 10]' in row['detail']
               for row in line['card']['rows'])
    assert line['display']['secondary'] is None
    assert line['summary'].count('атака 17, промах') == count and '99' not in line['summary']


def test_native_result_cards_use_public_saved_breakdowns(world):
    from lab.api.dmhub import _line
    _, player, _, campaign, character, session = world
    saved = event(campaign, session, player, character, 'ability', {
        'label': 'Луч холода', 'kind': 'spell', 'slot_level': 0,
        'spell_attack_bonus': 2, 'spell_save_dc': 10, 'damage_type': 'холод',
        'description': 'Первая строка.\nВторая строка.', 'components': 'В, С',
        'roll': {'formula': '1d20+2', 'values': [1], 'chosen': 1, 'modifier': 2, 'total': 3},
        'damage': {'formula': '1d8', 'total': 5, 'terms': [{'sides': 8, 'values': [5], 'sign': 1}]},
        'private_secret': 'never-export-this',
    })
    result = _line(saved)
    card = result['card']
    assert card['rows'] == [
        {'label': '1d20+2', 'value': 3, 'detail': '[1] · +2', 'tone': 'roll'},
        {'label': 'холод', 'value': 5, 'detail': '1d8: [5]', 'tone': 'damage'},
    ]
    assert card['tags'] == ['Заговор', 'Атака +2', 'СЛ 10']
    assert card['description'] == 'Первая строка.\nВторая строка.' and card['components'] == 'В, С'
    assert card['timestamp'] == int(saved.created_at.timestamp())
    assert 'private_secret' not in str(result) and 'never-export-this' not in str(result)
    fire = event(campaign, session, player, character, 'ability', {
        'label': 'Огненный шар', 'kind': 'spell', 'slot_level': 4, 'damage_type': 'огонь',
        'damage': {'total': 27, 'formula': '8d6'}, 'upcast': [{'formula': '1d6', 'total': 2}],
        'save': {'ability': 'dex', 'dc': 10, 'failed_damage': 27, 'success_damage': 13},
    })
    fire_card = _line(fire)['card']
    assert fire_card['rows'][0]['value'] == 27
    assert fire_card['saves'] == [{'ability': 'Ловкость', 'dc': 10, 'part': None, 'failed': 27, 'passed': 13}]
    assert 'усиление: 1d6' in fire_card['rows'][0]['detail']
    assert fire_card['tags'] == ['Ячейка 4 ур.']
    multi = event(campaign, session, player, character, 'ability', {
        'label': 'Лучи', 'kind': 'spell', 'parts': [
            {'roll': {'total': 19}, 'damage': {'total': 7}},
            {'roll': {'total': 12}, 'damage': {'total': 4}},
        ], 'total_damage': 11,
    })
    assert [r['value'] for r in _line(multi)['card']['rows']] == [19, 7, 12, 4, 11]


def test_sheet_bridge_bound_to_member_and_idempotent(world):
    dm, player, outsider, campaign, character, session = world
    settings = scoped('/api/integrations/dmhub/sheet-access/', campaign)
    created = post(client(player), settings, {'action': 'rotate'})
    assert created.status_code == 200
    token = created.json()['data']['token']
    assert token not in str(DMHubSheetAccess.objects.get(user=player).__dict__)
    bearer = APIClient(HTTP_AUTHORIZATION='Bearer ' + token)
    root = '/api/integrations/dmhub/sheets/'
    assert bearer.get(root).json()['data']['characters'][0]['id'] == character.pk
    detail = bearer.get(f'{root}{character.pk}/').json()['data']
    assert detail['sheet']['computed']['skills']['perception'] == 0
    assert bearer.get(root, HTTP_AUTHORIZATION='Bearer nonsense').status_code in (401, 403)
    other = Campaign.objects.create(name='Other', owner=outsider)
    Membership.objects.create(campaign=other, user=outsider, role='dm')
    foreign = other.character_set.create(owner=outsider, name='Secret')
    assert bearer.get(f'{root}{foreign.pk}/').status_code == 404

    roll = f'{root}{character.pk}/roll/'
    first = post(bearer, roll, {'kind': 'skill', 'key': 'perception'}, key='same-roll-key')
    assert first.status_code == 200
    again = post(bearer, roll, {'kind': 'skill', 'key': 'perception'}, key='same-roll-key')
    assert again.json() == first.json()
    assert RoomEvent.objects.filter(campaign=campaign, kind='roll').count() == 1
    assert post(bearer, roll, {'kind': 'skill', 'key': 'arcana'}, key='same-roll-key').status_code == 400
    assert post(bearer, roll, {'kind': 'skill', 'key': 'perception'}).status_code == 200

    resource = f'{root}{character.pk}/resources/'
    health = post(bearer, resource, {'action': 'damage', 'amount': 4}, key='same-damage-key')
    assert health.status_code == 200
    assert health.json()['data']['hp_current'] == 6
    assert post(bearer, resource, {'action': 'damage', 'amount': 4}, key='same-damage-key').json() == health.json()
    assert bearer.get(f'{root}{character.pk}/').json()['data']['sheet']['hp_current'] == 6

    spell = CharacterAbility.objects.create(character=character, name='Test spell',
                                            kind='spell', level=1, resolution='save', dice='2d6')
    sheet = character.sheet
    sheet.slots['1']['max'] = 1
    sheet.save()
    use = f'{root}{character.pk}/abilities/{spell.pk}/use/'
    response = post(bearer, use, {'slot_level': 1}, key='one-cast-key')
    assert response.status_code == 200, response.json()
    assert post(bearer, use, {'slot_level': 1}, key='one-cast-key').json() == response.json()
    sheet.refresh_from_db()
    assert sheet.slots['1']['used'] == 1
    assert post(bearer, use, {'slot_level': 1}).status_code == 400
    assert RoomEvent.objects.filter(campaign=campaign, kind='ability').count() == 1

    rotated = post(client(player), settings, {'action': 'rotate'}).json()['data']['token']
    assert bearer.get(root).status_code in (401, 403)
    fresh = APIClient(HTTP_AUTHORIZATION='Bearer ' + rotated)
    assert fresh.get(root).status_code == 200
    Membership.objects.filter(campaign=campaign, user=player).update(active=False)
    assert fresh.get(root).status_code == 403


def test_sheet_key_never_accepts_campaign_chat_key(world):
    dm, player, _, campaign, character, _ = world
    token = post(client(dm), scoped('/api/dm/integrations/dmhub/', campaign),
                 {'action': 'rotate'}).json()['data']['token']
    c = APIClient(HTTP_AUTHORIZATION='Bearer ' + token)
    assert c.get('/api/integrations/dmhub/sheets/').status_code in (401, 403)


def test_sheet_bridge_lua_whole_numbers_and_invalid_fractions(world):
    _, player, _, campaign, character, _ = world
    personal = post(client(player), scoped('/api/integrations/dmhub/sheet-access/', campaign),
                    {'action': 'rotate'}).json()['data']['token']
    bearer = APIClient(HTTP_AUTHORIZATION='Bearer ' + personal)
    root = f'/api/integrations/dmhub/sheets/{character.pk}/'
    sheet = bearer.get(root).json()['data']['sheet']
    response = post(bearer, root + 'resources/', {'action': 'damage', 'amount': 2.0},
                    key='lua-resource-key')
    assert response.status_code == 200, response.json()
    assert response.json()['data']['hp_current'] == sheet['hp_current'] - 2
    assert post(bearer, root + 'resources/', {'action': 'damage', 'amount': 2.0},
                key='lua-resource-key').json() == response.json()
    ability = CharacterAbility.objects.create(character=character, name='Lua spell',
        kind='spell', level=1, resolution='save', dice='2d6')
    sheet_model = character.sheet
    sheet_model.slots['1']['max'] = 1
    sheet_model.save()
    use = root + f'abilities/{ability.pk}/use/'
    for value in (1.5, True, '1', None, -1.0, 10.0):
        assert post(bearer, use, {'slot_level': value}).status_code == 400
    result = post(bearer, use, {'slot_level': 1.0}, key='lua-cast-key')
    assert result.status_code == 200, result.json()
    assert result.json()['data']['payload']['slot_level'] == 1
    assert post(bearer, use, {'slot_level': 1.0}, key='lua-cast-key').json() == result.json()
    sheet_model.refresh_from_db()
    assert sheet_model.slots['1']['used'] == 1
    for value in (0.5, True, '2', None, -1.0, 10001.0):
        assert post(bearer, root + 'resources/', {'action': 'damage', 'amount': value}).status_code == 400
    sheet_model.refresh_from_db()
    assert sheet_model.hp_current == sheet['hp_current'] - 2


@pytest.mark.parametrize('value', [float('nan'), float('inf'), float('-inf'), 1.25, True, '1', None])
def test_sheet_bridge_integer_rejects_non_integral_values(value):
    from rest_framework.exceptions import ValidationError
    from lab.api.dmhub_sheets import bridge_integer
    with pytest.raises(ValidationError):
        bridge_integer(value, 'amount')


def test_sheet_bridge_player_cannot_use_other_members_sheet(world):
    dm, player, outsider, campaign, character, _ = world
    second = campaign.character_set.create(owner=dm, name='Keeper')
    personal = post(client(player), scoped('/api/integrations/dmhub/sheet-access/', campaign),
                    {'action': 'rotate'}).json()['data']['token']
    p = APIClient(HTTP_AUTHORIZATION='Bearer ' + personal)
    root = '/api/integrations/dmhub/sheets/'
    assert [x['id'] for x in p.get(root).json()['data']['characters']] == [character.pk]
    assert p.get(f'{root}{second.pk}/').status_code == 403
    assert post(p, f'{root}{second.pk}/roll/', {'kind':'skill','key':'arcana'}).status_code == 403
    assert post(p, f'{root}{second.pk}/resources/', {'action':'damage','amount':5}).status_code == 403
    spell = CharacterAbility.objects.create(character=second, name='Attack', kind='attack')
    assert post(p, f'{root}{second.pk}/abilities/{spell.pk}/use/', {}).status_code == 403
    master_token = post(client(dm), scoped('/api/integrations/dmhub/sheet-access/', campaign),
                        {'action':'rotate'}).json()['data']['token']
    master = APIClient(HTTP_AUTHORIZATION='Bearer ' + master_token)
    assert {x['id'] for x in master.get(root).json()['data']['characters']} == {character.pk, second.pk}
