"""Owner-controlled health privacy shared by web and native DMHub projections."""
from lab.models import Character, SceneTarget


HEALTH_FIELDS = frozenset({
    'hp_current', 'hp_max', 'hp_temp', 'hp_before', 'hp_after', 'temp_absorbed',
    'death_successes', 'death_failures', 'final_healing',
})


def owns_health(sheet, user):
    return bool(sheet and sheet.character.kind == 'player' and sheet.character.owner_id == getattr(user, 'pk', None))


def health_hidden(sheet, user):
    return bool(sheet and sheet.character.kind == 'player' and sheet.hp_private and not owns_health(sheet, user))


def redact_health(value):
    if isinstance(value, dict):
        return {k: redact_health(v) for k, v in value.items() if k not in HEALTH_FIELDS}
    if isinstance(value, list):
        return [redact_health(v) for v in value]
    return value


def redact_replayed_health(data, campaign, user):
    """An old idempotent reply must obey the owner's current privacy setting."""
    def has_health(value):
        if isinstance(value, dict):
            return bool(HEALTH_FIELDS & value.keys()) or any(has_health(v) for v in value.values())
        return isinstance(value, list) and any(has_health(v) for v in value)

    if not has_health(data):
        return data
    private = set(Character.objects.filter(
        campaign=campaign, kind='player', sheet__hp_private=True,
    ).exclude(owner=user).values_list('pk', flat=True))
    if not private:
        return data
    targets = set(SceneTarget.objects.filter(
        session__campaign=campaign, source_id__in=private,
    ).values_list('pk', flat=True))

    def project(value, hidden=False):
        if isinstance(value, list):
            return [project(v, hidden) for v in value]
        if not isinstance(value, dict):
            return value
        hidden = hidden or any(
            type(value.get(key)) is int and value[key] in private for key in ('character', 'sheet')
        ) or (
            'targetable' in value and type(value.get('id')) is int and value['id'] in targets
        ) or (
            'source_event' in value and type(value.get('target')) is int and value['target'] in targets
        )
        result = {k: project(v, hidden) for k, v in value.items() if not hidden or k not in HEALTH_FIELDS}
        if hidden and ('hp_hidden' in value or 'targetable' in value):
            result['hp_hidden'] = True
        if hidden and 'hp_private' in value:
            result.update(hp_private=True, can_manage_hp_privacy=False)
        return result

    return project(data)
