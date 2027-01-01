"""Session tools shared by cookie-authenticated web and personal-token native APIs."""
from django.db.models import Q
from django.shortcuts import get_object_or_404
from rest_framework.exceptions import PermissionDenied, ValidationError

from lab.models import ActionPreference, Character, CharacterAbility, HealthChange, SceneTarget
from lab.services.sheets import CONDITIONS, active_session, controlled_character, event, sheet_for
from lab.api.common import is_dm


def health_snapshot(obj):
    fields = ('hp_current', 'hp_max', 'hp_temp', 'death_successes', 'death_failures', 'concentration_pending')
    return {key: getattr(obj, key) for key in fields if hasattr(obj, key)}


def record_health(campaign, user, obj, before, action, *, target=None, application=None):
    character = obj.character if hasattr(obj, 'character') else None
    row = HealthChange.objects.create(
        campaign=campaign, session=campaign.sessions.filter(status='active').first(),
        character=character, target=target, application=application, actor=user, action=action,
        before=before, after_version=obj.version,
    )
    return row


def health_changes(campaign, user):
    rows = HealthChange.objects.filter(campaign=campaign).select_related('character__sheet', 'target__session', 'actor', 'campaign')
    if not is_dm(campaign, user):
        rows = rows.filter(Q(actor=user) | Q(character__owner=user)).filter(Q(target__isnull=True) | Q(target__visible=True))
    return rows.order_by('-pk')


def health_change_data(row, user, *, master=None):
    name = row.target.name if row.target_id else row.character.name
    allowed = row.actor_id == user.pk or (is_dm(row.campaign, user) if master is None else master)
    obj = getattr(row.character, 'sheet', None) if row.character_id else row.target
    current = bool(obj and obj.version == row.after_version and (not row.character_id or row.character.active)
                   and (not row.target_id or row.target.active and row.target.session.status == 'active'))
    return {'id': row.pk, 'character': row.character_id, 'name': name, 'action': row.action, 'undone': row.undone,
            'actor': row.actor.first_name or 'Участник', 'created_at': row.created_at,
            'can_undo': allowed and not row.undone and current}


def undo_health(campaign, user, pk):
    if type(pk) is not int or pk < 1:
        raise ValidationError('Выберите запись истории')
    row = get_object_or_404(health_changes(campaign, user), pk=pk)
    if row.actor_id != user.pk and not is_dm(campaign, user):
        raise PermissionDenied('Отменить изменение может его автор или мастер')
    if row.undone:
        return health_change_data(row, user)
    if row.character_id and not row.character.active:
        raise ValidationError('Лист больше недоступен')
    if row.target_id and (not row.target.active or row.target.session.status != 'active'):
        raise ValidationError('Участник уже покинул активную сцену')
    obj = sheet_for(row.character) if row.character_id else row.target
    if obj.version != row.after_version:
        raise ValidationError('После этого действия данные изменились. Автоматическая отмена недоступна.')
    for key, value in row.before.items():
        setattr(obj, key, value)
    obj.version += 1
    obj.save()
    if row.application_id:
        row.application.status = 'undone'
        row.application.save(update_fields=['status', 'updated_at'])
        if row.target_id and row.character_id:
            SceneTarget.objects.filter(pk=row.target_id).update(version=row.target.version + 1)
    row.undone, row.undone_by = True, user
    row.save(update_fields=['undone', 'undone_by', 'updated_at'])
    session = campaign.sessions.filter(status='active').first()
    if session:
        event(campaign, session, user, row.character, 'health_undo',
              {'label': 'Изменение здоровья отменено', 'health_change': row.pk, 'target_name': row.target.name if row.target_id else row.character.name},
              'dm' if row.target_id and not row.target.visible else 'public')
    return health_change_data(row, user)


def favorite_data(character, user):
    return list(ActionPreference.objects.filter(
        user=user, character=character, action__active=True,
    ).order_by('shortcut', 'pk').values('action_id', 'shortcut'))


def update_favorite(campaign, user, pk, data):
    char = controlled_character(campaign, user, pk)
    if type(data.get('action')) is not int or data['action'] < 1:
        raise ValidationError('Выберите действие')
    action = get_object_or_404(CharacterAbility, character=char, pk=data.get('action'), active=True)
    if type(data.get('favorite')) is not bool:
        raise ValidationError('Укажите, закрепить ли действие')
    shortcut = data.get('shortcut')
    if shortcut is not None and (type(shortcut) is not int or not 1 <= shortcut <= 6):
        raise ValidationError('Клавиша избранного: слот от 1 до 6')
    if data['favorite']:
        if not ActionPreference.objects.filter(user=user, action=action).exists() and ActionPreference.objects.filter(user=user, character=char).count() >= 20:
            raise ValidationError('Можно закрепить до 20 действий')
        if shortcut is not None:
            ActionPreference.objects.filter(user=user, character=char, shortcut=shortcut).exclude(action=action).update(shortcut=None)
        ActionPreference.objects.update_or_create(user=user, action=action, defaults={'character': char, 'shortcut': shortcut})
    else:
        ActionPreference.objects.filter(user=user, action=action).delete()
    return {'favorites': favorite_data(char, user)}


def validate_durations(value, conditions):
    if not isinstance(value, dict) or set(value) - set(conditions) or any(type(v) is not int or not 0 <= v <= 1000 for v in value.values()):
        raise ValidationError('Длительности: активное состояние и целое число раундов от 0 до 1000')
    return value


def tick_conditions(sheet):
    updated = {key: max(0, turns - 1) for key, turns in sheet.condition_durations.items() if key in sheet.conditions}
    if updated != sheet.condition_durations:
        sheet.condition_durations = updated
        sheet.version += 1
        sheet.save(update_fields=['condition_durations', 'version', 'updated_at'])


def tick_round(session):
    """A shared sheet appearing twice in initiative ticks only once per full round."""
    ids = set(session.initiative.entries.exclude(character=None).values_list('character_id', flat=True))
    for target in session.scene_targets.filter(active=True).select_related('source', 'instance'):
        if target.uses_sheet:
            ids.add(target.sheet_character.pk)
    from lab.models import CharacterSheet
    for sheet in CharacterSheet.objects.filter(character_id__in=ids):
        tick_conditions(sheet)


def change_conditions(campaign, user, pk, data):
    char = controlled_character(campaign, user, pk)
    sheet = sheet_for(char)
    from lab.api.sheets import require_version
    require_version(sheet, data)
    command = data.get('command')
    if command in ('concentration_passed', 'concentration_failed'):
        sheet.concentration_pending = False
        if command == 'concentration_failed':
            sheet.conditions = [v for v in sheet.conditions if v != 'Концентрация']
            sheet.condition_durations.pop('Концентрация', None)
    else:
        name = data.get('condition')
        if name not in CONDITIONS:
            raise ValidationError('Неизвестное состояние')
        if command == 'remove':
            sheet.conditions = [v for v in sheet.conditions if v != name]
            sheet.condition_durations.pop(name, None)
            if name == 'Концентрация':
                sheet.concentration_pending = False
        elif command == 'set':
            rounds = data.get('rounds')
            if rounds is not None:
                validate_durations({name: rounds}, [name])
                sheet.condition_durations[name] = rounds
            else:
                sheet.condition_durations.pop(name, None)
            if name not in sheet.conditions:
                sheet.conditions.append(name)
        else:
            raise ValidationError('Выберите set или remove')
    sheet.version += 1
    sheet.save()
    session = campaign.sessions.filter(status='active').first()
    if session:
        event(campaign, session, user, char, 'condition', {'label': 'Состояния обновлены'})
    from lab.api.sheets import SheetSerializer
    return SheetSerializer(sheet, context={'user': user}).data
