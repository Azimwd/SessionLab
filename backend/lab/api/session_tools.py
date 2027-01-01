"""Identical session-tool operations for web sessions and personal DMHub keys."""
from django.shortcuts import get_object_or_404
from django.utils import timezone
from drf_spectacular.types import OpenApiTypes
from drf_spectacular.utils import extend_schema
from rest_framework.exceptions import PermissionDenied, ValidationError
from rest_framework.response import Response
from rest_framework.views import APIView

from lab.models import Character, EncounterPreset, SceneTarget
from lab.services.sheets import CONDITIONS, active_session, controlled_character, sheet_for
from lab.services.session_tools import (change_conditions, favorite_data, health_change_data,
                                       health_changes, undo_health, update_favorite, validate_durations)
from .common import campaign_for, is_dm, mutate
from .dmhub_edit import PersonalSheetAPI
from .dmhub_sheets import access_for, bridge_payload, response_for
from .sheets import require_version

PROTOCOL = 2


def diagnostics(campaign, user, query):
    session = campaign.sessions.filter(status='active').first()
    protocol = str(query.get('protocol', PROTOCOL))
    binding = None
    if query.get('game') and query.get('token'):
        rows = SceneTarget.objects.filter(session=session, active=True, dmhub_game=query['game'], dmhub_token=query['token'])
        if not is_dm(campaign, user):
            rows = rows.filter(source__owner=user, source__kind='player', visible=True)
        target = rows.select_related('source', 'instance').first()
        if target:
            binding = {'character': target.sheet_character.pk, 'name': target.name}
    return {'campaign': {'id': campaign.pk, 'name': campaign.name},
            'session': {'id': session.pk, 'name': session.name} if session else None,
            'server_time': timezone.now(), 'protocol': PROTOCOL, 'minimum_protocol': PROTOCOL,
            'compatible': protocol == str(PROTOCOL), 'binding': binding,
            'features': ['health_undo', 'timed_conditions', 'favorites', 'encounters']}


def preset_data(row):
    return {'id': row.pk, 'name': row.name, 'roster': row.roster, 'version': row.version}


def validated_roster(campaign, roster):
    from .scene import defenses, integer
    if not isinstance(roster, list) or not 1 <= len(roster) <= 20:
        raise ValidationError('Добавьте от 1 до 20 типов NPC')
    result = []
    for item in roster:
        if not isinstance(item, dict):
            raise ValidationError('Некорректная строка состава')
        source = get_object_or_404(Character, pk=integer(item.get('source'), 'Лист', 1, 2**63-1),
                                   campaign=campaign, kind='npc', active=True, scene_copy__isnull=True)
        name = item.get('name', source.name)
        conditions = item.get('conditions', [])
        if not isinstance(name, str) or not 1 <= len(name.strip()) <= 85:
            raise ValidationError('Название NPC: от 1 до 85 символов')
        if not isinstance(conditions, list) or any(type(v) is not str or v not in CONDITIONS for v in conditions):
            raise ValidationError('Неизвестное состояние в составе')
        durations = validate_durations(item.get('condition_durations', {}), conditions)
        if type(item.get('visible', True)) is not bool or type(item.get('targetable', True)) is not bool:
            raise ValidationError('Видимость и доступность цели: переключатели')
        result.append({'source': source.pk, 'count': integer(item.get('count', 1), 'Количество', 1, 20),
                       'name': name.strip(), 'defenses': defenses(item.get('defenses', {})),
                       'conditions': list(dict.fromkeys(conditions)), 'condition_durations': durations, 'visible': item.get('visible', True),
                       'targetable': item.get('targetable', True)})
    if sum(item['count'] for item in result) > 200:
        raise ValidationError('В составе может быть не более 200 NPC')
    return result


def current_roster(campaign):
    import re
    from .scene import target_sheet
    rows = SceneTarget.objects.filter(session=active_session(campaign), active=True, source__kind='npc').select_related('source__sheet', 'instance__sheet')
    grouped = {}
    for row in rows:
        sheet = target_sheet(row) if row.uses_sheet else None
        conditions = sheet.conditions if sheet else row.conditions
        durations = {k: v for k, v in sheet.condition_durations.items() if k in conditions} if sheet else {}
        name = re.sub(r'\s*№\s*\d+$', '', row.name).strip()
        key = (row.source_id, name, row.visible, row.targetable, tuple(sorted(row.defenses.items())), tuple(conditions), tuple(sorted(durations.items())))
        if key not in grouped:
            grouped[key] = {'source': row.source_id, 'name': name, 'count': 0,
                            'visible': row.visible, 'targetable': row.targetable, 'defenses': row.defenses,
                            'conditions': conditions, 'condition_durations': durations}
        grouped[key]['count'] += 1
    return [{**item, 'count': min(20, item['count']-start)}
            for item in grouped.values() for start in range(0, item['count'], 20)]


def tools_data(campaign, user, query):
    master = is_dm(campaign, user)
    data = {'diagnostics': diagnostics(campaign, user, query), 'conditions': list(CONDITIONS),
            'health_changes': [health_change_data(row, user, master=master) for row in health_changes(campaign, user)[:40]]}
    if master:
        data['presets'] = [preset_data(row) for row in EncounterPreset.objects.filter(campaign=campaign, active=True).order_by('name', 'pk')]
    if query.get('character'):
        char = controlled_character(campaign, user, query['character'])
        data['favorites'] = favorite_data(char, user)
    return data


def command(campaign, user, data):
    action = data.get('command')
    if action == 'undo':
        return undo_health(campaign, user, data.get('change'))
    if action == 'favorite':
        return update_favorite(campaign, user, data.get('character'), data)
    if action == 'condition':
        return change_conditions(campaign, user, data.get('character'), {**data, 'command': data.get('operation')})
    if not is_dm(campaign, user):
        raise PermissionDenied('Составы встреч доступны только мастеру')
    if action in ('preset_save', 'preset_archive', 'preset_apply'):
        if 'preset' in data and (type(data['preset']) is not int or data['preset'] < 1):
            raise ValidationError('Выберите сохранённый состав')
        row = get_object_or_404(EncounterPreset, campaign=campaign, pk=data['preset'], active=True) if data.get('preset') else None
        if action != 'preset_save' and row is None:
            raise ValidationError('Выберите сохранённый состав')
        if action == 'preset_save':
            name = data.get('name', '')
            if not isinstance(name, str) or not 1 <= len(name.strip()) <= 80:
                raise ValidationError('Название встречи: от 1 до 80 символов')
            roster = validated_roster(campaign, current_roster(campaign) if data.get('from_scene') is True else data.get('roster'))
            if row:
                require_version(row, data)
                row.name, row.roster = name.strip(), roster
                row.version += 1
                row.save()
            else:
                if EncounterPreset.objects.filter(campaign=campaign, active=True).count() >= 100:
                    raise ValidationError('Можно сохранить до 100 составов')
                row = EncounterPreset.objects.create(campaign=campaign, owner=user, name=name.strip(), roster=roster)
            return preset_data(row)
        require_version(row, data)
        if action == 'preset_archive':
            row.active = False
            row.version += 1
            row.save()
            return {'archived': True}
        roster = validated_roster(campaign, row.roster)
        session = active_session(campaign)
        from .scene import create_scene_targets, target_data
        created = []
        for item in roster:
            source = Character.objects.get(pk=item['source'], campaign=campaign)
            targets = create_scene_targets(session, source, item['count'], item['name'], item['defenses'])
            for target in targets:
                target.visible, target.targetable = item['visible'], item['targetable']
                target.save(update_fields=['visible', 'targetable', 'updated_at'])
                sheet = sheet_for(target.sheet_character)
                sheet.conditions, sheet.condition_durations = item['conditions'], item['condition_durations']
                sheet.concentration_pending = False
                sheet.version += 1
                sheet.save()
            created.extend(targets)
        return {'targets': [target_data(t, True, user) for t in created]}
    raise ValidationError('Неизвестная команда инструментов сессии')


class SessionTools(APIView):
    @extend_schema(responses=OpenApiTypes.OBJECT)
    def get(self, request):
        return Response(tools_data(campaign_for(request), request.user, request.query_params), headers={'Cache-Control': 'no-store'})

    @extend_schema(request=OpenApiTypes.OBJECT, responses=OpenApiTypes.OBJECT)
    def post(self, request):
        return mutate(request, None, lambda c: command(c, request.user, request.data))


class NativeSessionTools(PersonalSheetAPI):
    @extend_schema(responses=OpenApiTypes.OBJECT)
    def get(self, request):
        access = access_for(request)
        return Response(tools_data(access.campaign, access.user, request.query_params), headers={'Cache-Control': 'no-store'})

    @extend_schema(request=OpenApiTypes.OBJECT, responses=OpenApiTypes.OBJECT)
    def post(self, request):
        access, data = access_for(request), bridge_payload(request)
        return response_for(request, access, lambda c, u: command(c, u, data))
