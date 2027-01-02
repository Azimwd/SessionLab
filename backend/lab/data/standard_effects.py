"""Original mechanical deck, revision 3. Numerical application remains manual."""
from pathlib import Path


def definitions():
    lines = Path(__file__).with_name('effects_v3.txt').read_text(encoding='utf-8').strip().splitlines()
    if len(lines) != 120:
        raise ValueError('The standard deck must contain exactly 120 effects')
    for index, line in enumerate(lines, 1):
        title, text = line.split('|', 1)
        category = ['gift', 'complication', 'paradox'][(index-1)//40]
        yield {
            'code': f'std-effect-{index:03}', 'title': title, 'summary': text[:297],
            'description': text, 'mechanic': text, 'category': category,
            'rarity': 'rare' if index in {35, 90, 91, 119} else 'uncommon' if index % 4 == 0 else 'common',
            'duration': 'До конца сессии; точный срок указан в карточке', 'use_limit': 1,
            'activation': 'Примените числовой бонус или штраф в указанный момент и отметьте карточку использованной. Изменения в листе вносятся вручную.',
            'requires_approval': False,
            'mechanic_type': 'table',
            'parameters': {'standard_index': index, 'deck_revision': 3},
            'color': {'gift': '#315CD8', 'complication': '#A34934', 'paradox': '#167C66'}[category],
            'homebrew': True,
        }
