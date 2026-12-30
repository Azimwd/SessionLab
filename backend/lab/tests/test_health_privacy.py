import secrets

from lab.models import Membership, RoomEvent
from lab.services.sheets import sheet_for

from .test_api import client, post, scoped, world
from .test_dmhub_dice import personal
from .test_scene import event


SHEETS = '/api/integrations/dmhub/sheets/'
TOKENS = '/api/integrations/dmhub/token-scene/'
HEALTH = {'hp_current', 'hp_max', 'hp_temp', 'hp_before', 'hp_after', 'temp_absorbed',
          'death_successes', 'death_failures', 'final_healing'}


def patch_sheet(api, campaign, char, data, key=None):
    return api.patch(scoped(f'/api/characters/{char.pk}/sheet/', campaign), data,
                     format='json', HTTP_IDEMPOTENCY_KEY=key or secrets.token_hex(16))


def privacy(world, hidden=True, native=False):
    _, player, _, campaign, char, _ = world
    sheet = sheet_for(char)
    body = {'version': sheet.version, 'hp_private': hidden}
    response = post(personal(player, campaign), f'{SHEETS}{char.pk}/edit/', body) if native else patch_sheet(
        client(player), campaign, char, body,
    )
    assert response.status_code == 200, response.json()
    return response.json()['data']


def assert_no_health(data):
    if isinstance(data, dict):
        assert not HEALTH & data.keys(), data
        for value in data.values():
            assert_no_health(value)
    elif isinstance(data, list):
        for value in data:
            assert_no_health(value)


def test_only_player_owner_controls_privacy_and_default_visibility_is_preserved(world):
    dm, player, other, campaign, char, _ = world
    sheet = sheet_for(char)
    path = scoped(f'/api/characters/{char.pk}/sheet/', campaign)
    response = client(dm).get(path)
    assert response['Cache-Control'] == 'no-store'
    before = response.json()['data']
    assert before['hp_current'] == 10 and not before['hp_private'] and not before['hp_hidden']
    assert not before['can_manage_hp_privacy']
    assert client(player).get(path).json()['data']['can_manage_hp_privacy']
    own = privacy(world)
    assert own['hp_private'] and not own['hp_hidden'] and own['hp_current'] == 10
    hidden = client(dm).get(path).json()['data']
    assert hidden['hp_hidden'] and hidden['armor_class'] == 10
    assert_no_health(hidden)
    sheet.refresh_from_db()
    for data in ({'hp_private': False}, {'hp_current': 1}, {'hp_max': 100}):
        assert patch_sheet(client(dm), campaign, char, {'version': sheet.version, **data}).status_code == 403
        assert post(personal(dm, campaign), f'{SHEETS}{char.pk}/edit/', {'version': sheet.version, **data}).status_code == 403
    Membership.objects.create(campaign=campaign, user=other)
    assert patch_sheet(client(other), campaign, char, {'version': sheet.version, 'hp_private': False}).status_code == 403
    # A master can still edit non-health details without receiving the hidden values.
    edited = patch_sheet(client(dm), campaign, char, {'version': sheet.version, 'speed': 40})
    assert edited.status_code == 200 and edited.json()['data']['speed'] == 40
    assert_no_health(edited.json()['data'])
    sheet.refresh_from_db()
    assert (sheet.hp_current, sheet.hp_max, sheet.hp_private) == (10, 10, True)


def test_room_scene_and_token_hud_project_health_for_each_viewer(world):
    dm, player, other, campaign, char, session = world
    master, owner = personal(dm, campaign), personal(player, campaign)
    enroll = {'command': 'enroll', 'session': session.pk, 'game': 'privacy-game',
              'tokens': [{'token': 'hero-token', 'sheet': char.pk}]}
    result = post(master, TOKENS, enroll, 'privacy-enroll-once')
    assert result.status_code == 200, result.json()
    privacy(world)
    master_rows = master.get(TOKENS + '?game=privacy-game').json()['data']['targets']
    owner_rows = owner.get(TOKENS + '?game=privacy-game').json()['data']['targets']
    assert master_rows[0]['name'] == char.name and master_rows[0]['armor_class'] == 10
    assert master_rows[0]['hp_hidden'] and owner_rows[0]['hp_current'] == 10
    assert_no_health(master_rows)
    replay = post(master, TOKENS, enroll, 'privacy-enroll-once')
    assert replay.status_code == 200
    assert_no_health(replay.json()['data'])
    for path in ('/api/scene/targets/',):
        rows = client(dm).get(scoped(path, campaign)).json()['data']['targets']
        assert rows[0]['name'] == char.name and rows[0]['hp_hidden']
        assert_no_health(rows)
    native_scene = master.get('/api/integrations/dmhub/scene/').json()['data']
    assert native_scene['targets'][0]['hp_hidden']
    assert_no_health(native_scene)
    for user in (dm, player):
        api = client(user)
        data = api.get(scoped('/api/room/', campaign)).json()['data']['party'][0]
        if user == player:
            assert data['hp_current'] == 10
        else:
            assert data['hp_hidden']
            assert_no_health(data)
    response = master.get(f'{SHEETS}{char.pk}/')
    assert response['Cache-Control'] == 'no-store'
    hidden_sheet = response.json()['data']['sheet']
    assert hidden_sheet['hp_hidden']
    assert_no_health(hidden_sheet)
    target = session.scene_targets.get()
    path = scoped(f'/api/scene/targets/{target.pk}/', campaign)
    assert client(dm).patch(path, {'version': target.version, 'hp_current': 0}, format='json',
                            HTTP_IDEMPOTENCY_KEY='hidden-target-edit').status_code == 403


def test_old_resource_events_and_idempotent_replies_obey_current_privacy(world):
    dm, player, _, campaign, char, _ = world
    master, native_master = client(dm), personal(dm, campaign)
    path = scoped(f'/api/characters/{char.pk}/resources/', campaign)
    body = {'action': 'damage', 'amount': 1}
    assert post(master, path, body, 'old-web-resource').json()['data']['hp_current'] == 9
    native_path = f'{SHEETS}{char.pk}/resources/'
    assert post(native_master, native_path, body, 'old-native-resource').json()['data']['hp_current'] == 8
    assert RoomEvent.objects.filter(character=char, kind='resource').count() == 2
    privacy(world)
    for response in (post(master, path, body, 'old-web-resource'),
                     post(native_master, native_path, body, 'old-native-resource')):
        assert response.status_code == 200 and response.json()['data']['hp_hidden']
        assert_no_health(response.json()['data'])
    sheet = sheet_for(char)
    assert sheet.hp_current == 8
    for user in (dm, player):
        entries = client(user).get(scoped('/api/room/events/', campaign)).json()['data']['results']
        if user == player:
            assert entries[0]['payload']['hp_current'] == 8
        else:
            assert_no_health(entries)


def test_damage_history_and_replayed_resolution_do_not_reveal_hidden_target_hp(world):
    dm, _, _, campaign, char, _ = world
    master = client(dm)
    target = post(master, scoped('/api/scene/targets/', campaign), {'source': char.pk}).json()['data']['targets'][0]
    source = event(world, save=True)
    body = {'source_event': source.pk, 'part_index': 0, 'targets': [target['id']],
            'outcomes': {str(target['id']): {'save_outcome': 'failure'}}}
    path = scoped('/api/scene/damage/', campaign)
    result = post(master, path, body, 'damage-before-hide')
    assert result.status_code == 200, result.json()
    assert 'hp_after' in result.json()['data'][0]['resolution']
    privacy(world)
    for response in (master.get(path), post(master, path, body, 'damage-before-hide'),
                     personal(dm, campaign).get('/api/integrations/dmhub/scene/')):
        assert response.status_code == 200
        assert_no_health(response.json()['data'])


def test_native_privacy_toggle_is_shared_with_web_and_versioned(world):
    dm, _, _, campaign, char, _ = world
    own = privacy(world, native=True)
    assert own['hp_private'] and own['hp_current'] == 10
    assert client(dm).get(scoped(f'/api/characters/{char.pk}/sheet/', campaign)).json()['data']['hp_hidden']
    stale = patch_sheet(client(world[1]), campaign, char, {'version': own['version'] - 1, 'hp_private': False})
    assert stale.status_code == 409
    own = privacy(world, hidden=False, native=True)
    assert not own['hp_private']
    public = client(dm).get(scoped(f'/api/characters/{char.pk}/sheet/', campaign)).json()['data']
    assert not public['hp_hidden'] and public['hp_current'] == 10
