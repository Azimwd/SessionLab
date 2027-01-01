"""Original SessionLab deck, revision 2. Table adjudication remains manual."""
from pathlib import Path


def definitions():
    lines = Path(__file__).with_name('effects_v2.txt').read_text(encoding='utf-8').strip().splitlines()
    if len(lines) != 120:
        raise ValueError('The standard deck must contain exactly 120 effects')
    narrative = {11, 27, 28, 29, 30, 32, 33, 34, 38, *range(50, 59), 65, 66, 67, 68, 69,
                 75, 76, 77, 78, 79, 84, 88, 90, 91, 95, 96, 99, 105, 107, 109, 113, 115, 118}
    for index, line in enumerate(lines, 1):
        title, text = line.split('|', 1)
        category = ['gift', 'complication', 'paradox'][(index-1)//40]
        yield {
            'code': f'std-effect-{index:03}', 'title': title, 'summary': text[:297],
            'description': text, 'mechanic': text, 'category': category,
            'rarity': 'rare' if index in {35, 90, 91, 119} else 'uncommon' if index % 4 == 0 else 'common',
            'duration': 'Одно применение до конца текущей сессии; сроки в тексте', 'use_limit': 1,
            'activation': 'Объявите применение за столом в указанный момент. Числа и состояния в листе меняются вручную; эта отметка учитывает использование карточки.',
            'requires_approval': index in narrative,
            'mechanic_type': 'choice3' if index == 119 else 'narrative' if index in narrative else 'table',
            'parameters': {'standard_index': index, 'deck_revision': 2},
            'color': {'gift': '#315CD8', 'complication': '#A34934', 'paradox': '#167C66'}[category],
            'homebrew': True,
        }
