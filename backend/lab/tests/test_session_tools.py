import pytest

from lab.models import Character, CharacterAbility, HealthChange, InitiativeEntry, InitiativeTracker, Membership
from lab.services.sheets import sheet_for
from .test_api import client, post, scoped, world
from .test_dmhub_dice import personal

ROOT = '/api/session-tools/'
NATIVE = '/api/integrations/dmhub/session-tools/'


def tools(api, campaign):
    response = api.get(scoped(ROOT, campaign))
    assert response.status_code == 200, response.json()
    return response.json()['data']


def test_undo_restores_health_once_and_rejects_later_changes(world):
    dm, player, _, campaign, char, _ = world
    sheet = sheet_for(char)
    sheet.hp_temp = 3
    sheet.save()
    api = client(player)
    path = scoped(f'/api/characters/{char.pk}/resources/', campaign)
    assert post(api, path, {'action': 'damage', 'amount': 6}).status_code == 200
    row = tools(api, campaign)['health_changes'][0]
    assert 'before' not in row
    body = {'command': 'undo', 'change': row['id']}
    assert post(api, scoped(ROOT, campaign), body).status_code == 200
    assert post(api, scoped(ROOT, campaign), body).status_code == 200
    sheet.refresh_from_db()
    assert (sheet.hp_current, sheet.hp_temp) == (10, 3)
    post(api, path, {'action': 'damage', 'amount': 4})
    old = HealthChange.objects.latest('pk')
    post(api, path, {'action': 'heal', 'amount': 1})
    assert post(client(dm), scoped(ROOT, campaign), {'command': 'undo', 'change': old.pk}).status_code == 400


def test_health_history_does_not_disclose_private_snapshots_or_allow_other_player_undo(world):
    dm, player, other, campaign, char, _ = world
    Membership.objects.create(campaign=campaign, user=other)
    sh = sheet_for(char)
    sh.hp_private = True
    sh.save()
    post(client(player), scoped(f'/api/characters/{char.pk}/resources/', campaign), {'action': 'damage', 'amount': 1})
    rows = tools(client(dm), campaign)['health_changes']
    assert len(rows) == 1 and 'hp_current' not in str(rows) and 'before' not in str(rows)
    assert tools(client(other), campaign)['health_changes'] == []
    assert post(client(other), scoped(ROOT, campaign), {'command': 'undo', 'change': rows[0]['id']}).status_code == 404


def test_conditions_round_expiry_and_explicit_concentration_outcome(world):
    dm, player, _, campaign, char, session = world
    api = client(player)
    sh = sheet_for(char)
    response = post(api, scoped(ROOT, campaign), {'command': 'condition', 'operation': 'set',
                    'character': char.pk, 'condition': 'Концентрация', 'rounds': 1, 'version': sh.version})
    assert response.status_code == 200, response.json()
    tracker = InitiativeTracker.objects.create(session=session, running=True, round_number=1)
    entry = InitiativeEntry.objects.create(tracker=tracker, character=char, name=char.name)
    tracker.current = entry
    tracker.save()
    response = post(client(dm), scoped('/api/room/initiative/', campaign), {'action': 'next', 'version': tracker.version})
    assert response.status_code == 200, response.json()
    sh.refresh_from_db()
    assert sh.condition_durations == {'Концентрация': 0} and 'Концентрация' in sh.conditions
    post(api, scoped(f'/api/characters/{char.pk}/resources/', campaign), {'action': 'damage', 'amount': 1})
    sh.refresh_from_db()
    assert sh.concentration_pending
    result = post(personal(player, campaign), NATIVE, {'command': 'condition', 'character': char.pk,
                  'operation': 'concentration_failed', 'version': sh.version})
    assert result.status_code == 200, result.json()
    sh.refresh_from_db()
    assert not sh.concentration_pending and sh.conditions == [] and sh.condition_durations == {}


def test_favorites_are_personal_and_shortcuts_move_between_actions(world):
    dm, player, _, campaign, char, _ = world
    a = CharacterAbility.objects.create(character=char, name='Sword', kind='attack')
    b = CharacterAbility.objects.create(character=char, name='Bow', kind='attack')
    for action in (a, b):
        result = post(personal(player, campaign), NATIVE, {'command': 'favorite', 'character': char.pk,
                      'action': action.pk, 'favorite': True, 'shortcut': 1})
        assert result.status_code == 200, result.json()
    data = client(player).get(scoped(ROOT, campaign) + f'&character={char.pk}').json()['data']
    assert {r['action_id']: r['shortcut'] for r in data['favorites']} == {a.pk: None, b.pk: 1}
    assert client(dm).get(scoped(ROOT, campaign) + f'&character={char.pk}').json()['data']['favorites'] == []


def test_presets_validate_sources_and_apply_counts_atomically(world):
    dm, player, _, campaign, char, session = world
    npc = Character.objects.create(campaign=campaign, owner=dm, name='Guard', kind='npc')
    api, path = client(dm), scoped(ROOT, campaign)
    body = {'command': 'preset_save', 'name': 'Ambush', 'roster': [{'source': npc.pk, 'count': 2, 'visible': False}]}
    assert post(client(player), path, body).status_code == 403
    row = post(api, path, body).json()['data']
    assert post(api, path, {'command': 'preset_apply', 'preset': row['id'], 'version': row['version']}).status_code == 200
    targets = session.scene_targets.filter(active=True)
    assert targets.count() == 2 and not targets.filter(visible=True).exists()
    assert len({t.sheet_character.pk for t in targets}) == 2
    invalid = {**body, 'roster': [{'source': npc.pk, 'count': 1}, {'source': char.pk, 'count': 1}]}
    assert post(api, path, invalid).status_code == 404
    assert len(tools(api, campaign)['presets']) == 1


def test_diagnostics_report_protocol_and_do_not_reveal_foreign_binding(world):
    _, player, _, campaign, char, _ = world
    native = personal(player, campaign)
    response = native.get(NATIVE + '?protocol=1&game=unbound&token=unknown')
    assert response.status_code == 200
    diagnostic = response.json()['data']['diagnostics']
    assert diagnostic['campaign']['id'] == campaign.pk and diagnostic['session']
    assert not diagnostic['compatible'] and diagnostic['protocol'] == 2 and diagnostic['binding'] is None


def test_scene_undo_restores_the_right_instance_and_keeps_retired_history_readable(world):
    from .test_scene import targets, event, send
    from lab.api.scene import target_sheet
    from lab.models import SceneTarget, DamageApplication
    dm, player, _, campaign, _, _ = world
    _, rows = targets(world)
    target = SceneTarget.objects.get(pk=rows[-1]['id'])
    sheet = target_sheet(target)
    before = sheet.hp_current
    damage = event(world, amount=4)
    assert send(world, damage, [target.pk], {}).status_code == 200
    ledger = HealthChange.objects.get(application__source_event=damage)
    assert post(personal(player, campaign), NATIVE, {'command':'undo','change':ledger.pk}).status_code == 200
    sheet.refresh_from_db()
    assert sheet.hp_current == before
    assert DamageApplication.objects.get(source_event=damage).status == 'undone'
    target.refresh_from_db()
    response = post(client(dm), scoped(ROOT, campaign), {'command':'preset_save','name':'Сохранённый дозор','from_scene':True})
    assert response.status_code == 200, response.json()
    # The original archive operation retires the scene copy and removes its sheet.
    from lab.services.scene_instances import retire_scene_npc
    retire_scene_npc(target)
    target.save()
    response = tools(client(dm), campaign)
    assert not next(row for row in response['health_changes'] if row['id']==ledger.pk)['can_undo']


def test_saved_scene_preserves_condition_duration_and_custom_base_name(world):
    dm, _, _, campaign, _, session = world
    npc = Character.objects.create(campaign=campaign, owner=dm, name='Страж', kind='npc')
    api, path = client(dm), scoped(ROOT, campaign)
    initial = post(api, path, {'command':'preset_save','name':'Дозор','roster':[{'source':npc.pk,'count':2,
                        'name':'Северный дозор','conditions':['Отравлен'],'condition_durations':{'Отравлен':3}}]}).json()['data']
    assert post(api, path, {'command':'preset_apply','preset':initial['id'],'version':initial['version']}).status_code == 200
    saved = post(api, path, {'command':'preset_save','name':'С карты','from_scene':True}).json()['data']
    assert len(saved['roster']) == 1 and saved['roster'][0]['count'] == 2
    assert saved['roster'][0]['name'] == 'Северный дозор' and saved['roster'][0]['condition_durations'] == {'Отравлен':3}
