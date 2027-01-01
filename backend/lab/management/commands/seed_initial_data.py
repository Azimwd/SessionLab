from pathlib import Path
from django.core.management.base import BaseCommand
from django.db import transaction
from django.core.management import call_command
from lab.models import EffectDefinition, QuestDefinition, Campaign
from lab.services.casino import ensure_configs


class Command(BaseCommand):
    help = "Idempotently create/update exactly 120 standard effects and 42 quests; never touch custom codes."

    @transaction.atomic
    def handle(self, *args, **options):
        root = Path(__file__).resolve().parents[2] / "data"
        from lab.data.standard_effects import definitions
        quests = (root / "quests.txt").read_text(encoding="utf-8").strip().splitlines()
        assert len(quests) == 42
        for values in definitions():
            code = values.pop('code')
            EffectDefinition.objects.update_or_create(code=code, defaults=values)
        for i, line in enumerate(quests, 1):
            title, description = line.split("|", 1)
            category = (
                "Отыгрыш персонажа"
                if i <= 12
                else "Взаимодействие с союзниками"
                if i <= 22
                else "Исследование мира"
                if i <= 32
                else "Социальные задания"
                if i <= 37
                else "Боевые и тактические задания"
            )
            QuestDefinition.objects.update_or_create(
                code=f"std-quest-{i:03}",
                defaults={
                    "title": title,
                    "description": description,
                    "category": category,
                    "reward": 5
                    if i in {6, 9, 22, 27, 37}
                    else 15
                    if i in {7, 18, 21, 30, 38, 42}
                    else 10,
                    "difficulty": "easy"
                    if i in {6, 9, 22, 27, 37}
                    else "hard"
                    if i in {7, 18, 21, 30, 38, 42}
                    else "normal",
                },
            )
        call_command("seed_spells")
        for campaign in Campaign.objects.all():
            ensure_configs(campaign)
        self.stdout.write(
            self.style.SUCCESS(
                "120 effects · 42 quests · 7 game defaults per campaign."
            )
        )
