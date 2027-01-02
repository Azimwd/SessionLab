from lab.models import Campaign, Membership, RoomEvent
from .test_api import world, client, post, scoped


def test_visual_feed_baseline_scope_privacy_and_projection(world):
    dm, player, outsider, campaign, char, session = world
    path = scoped('/api/room/dice-events/', campaign)
    public = post(client(player), scoped('/api/room/rolls/', campaign),
                  {'character': char.id, 'kind': 'custom', 'formula': '2d20+1d8', 'visibility': 'public'}).json()['data']
    private = post(client(player), scoped('/api/room/rolls/', campaign),
                   {'character': char.id, 'kind': 'custom', 'formula': '1d6', 'visibility': 'dm'}).json()['data']
    baseline = client(dm).get(path)
    assert baseline['Cache-Control'] == 'no-store'
    assert baseline.json()['data'] == {'cursor': private['id'], 'events': [], 'more': False}
    feed = client(player).get(path + '&cursor=0').json()['data']
    assert [e['id'] for e in feed['events']] == [public['id']]
    assert len(feed['events'][0]['dice']) == 3
    assert set(feed['events'][0]) == {'id', 'actor', 'session', 'dice', 'title'}
    assert client(dm).get(path + '&cursor=0').json()['data']['events'][-1]['id'] == private['id']
    assert [e['id'] for e in client(dm).get(path + '&cursor=0&view=player').json()['data']['events']] == [public['id']]
    assert client(outsider).get(path).status_code == 403
    other = Campaign.objects.create(name='Other', owner=outsider)
    Membership.objects.create(campaign=other, user=outsider, role='dm')
    other_session = other.sessions.create(name='Foreign', status='active')
    RoomEvent.objects.create(campaign=other, session=other_session, actor=outsider, kind='roll', payload={'roll': {'terms': [{'sides': 20, 'values': [19]}]}})
    assert len(client(dm).get(path + '&cursor=0').json()['data']['events']) == 2
    assert client(dm).get(path + f'&cursor={private["id"]}').json()['data']['events'] == []
    for bad in ('-1', 'NaN', '1.2', '9223372036854775808'):
        assert client(dm).get(path + '&cursor=' + bad).status_code == 400


def test_visual_feed_advances_over_nonrolls_and_does_not_repeat_damage(world):
    dm, player, outsider, campaign, char, session = world
    for i in range(55):
        RoomEvent.objects.create(campaign=campaign, session=session, actor=dm, kind='damage',
                                 payload={'source_event': 1, 'hp_current': 999, 'roll': {'values': [20]}})
    path = scoped('/api/room/dice-events/', campaign)
    first = client(player).get(path + '&cursor=0').json()['data']
    assert first['more'] and first['events'] == []
    second = client(player).get(path + f'&cursor={first["cursor"]}').json()['data']
    assert not second['more'] and second['events'] == [] and second['cursor'] > first['cursor']
    campaign.memberships.filter(user=player).delete()
    assert client(player).get(path + '&cursor=0').status_code == 403
