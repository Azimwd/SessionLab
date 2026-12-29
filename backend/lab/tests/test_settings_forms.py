from copy import deepcopy
import secrets

import pytest
from rest_framework.test import APIClient

from lab.models import Campaign, Membership, User, default_settings
from lab.services.casino import ensure_configs
from lab.services.casino_math import DEFAULT_RULES


@pytest.fixture
def settings_world(db):
    user = User.objects.create_user(username="settings-dm", email="settings@example.test")
    settings = {**default_settings(), "quest_limit": 6, "initial_balance": 350, "casino_enabled": False}
    campaign = Campaign.objects.create(name="Настройки", owner=user, settings=settings)
    Membership.objects.create(campaign=campaign, user=user, role="dm")
    ensure_configs(campaign)
    client = APIClient()
    client.force_authenticate(user)
    return client, campaign


def patch(client, path, payload):
    return client.patch(path, payload, format="json", HTTP_IDEMPOTENCY_KEY=secrets.token_hex(16))


def test_partial_campaign_settings_preserve_other_values(settings_world):
    client, campaign = settings_world
    before = deepcopy(campaign.settings)
    response = patch(client, f"/api/campaigns/{campaign.pk}/", {"settings": {"effect_limit": 3}})
    assert response.status_code == 200, response.data
    campaign.refresh_from_db()
    assert campaign.settings == {**before, "effect_limit": 3}


def test_empty_settings_patch_preserves_existing_campaign(settings_world):
    client, campaign = settings_world
    before = deepcopy(campaign.settings)
    response = patch(client, f"/api/campaigns/{campaign.pk}/", {"settings": {}})
    assert response.status_code == 200
    campaign.refresh_from_db()
    assert campaign.settings == before


@pytest.mark.parametrize("game", DEFAULT_RULES)
def test_game_forms_accept_existing_rules_and_reject_bad_limits(settings_world, game):
    client, campaign = settings_world
    path = f"/api/dm/config/{game}/?campaign={campaign.pk}"
    rules = deepcopy(DEFAULT_RULES[game])
    response = patch(client, path, {"rules": rules, "enabled": True, "min_bet": 2, "max_bet": 250})
    assert response.status_code == 200, response.data
    assert response.data["rules"] == rules
    response = patch(client, path, {"min_bet": 251, "max_bet": 250})
    assert response.status_code == 400
