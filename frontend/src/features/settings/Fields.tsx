import { useEffect, useState, type ReactNode } from "react";
import { Plus, X } from "lucide-react";
import { Button, Field } from "../../components/ui";
import type { Json } from "../../api/client";

export const categoryNames: Record<string, string> = { gift: "Дар", complication: "Осложнение", paradox: "Парадокс" };
const names: Record<string, string> = {
  ...categoryNames, payouts: "Полные выплаты", exact_payouts: "Выплаты за точную сумму",
  low: "Меньше 7", high: "Больше 7", seven: "Ровно 7", number: "Одно число", red: "Красное", black: "Чёрное",
  even: "Чётное", odd: "Нечётное", dozen: "Дюжина", heads: "Орёл", tails: "Решка",
  multiplier: "Множитель выплаты", pair_multiplier: "Множитель за пару", symbols: "Символы", sectors: "Секторы",
  label: "Название", weight: "Вес", active: "Включено", color: "Цвет", exact_enabled: "Ставки на точную сумму",
  blackjack_profit: "Прибыль за Blackjack", hit_soft_17: "Дилер берёт карту на мягких 17", ace: "Туз", tie: "При равенстве", edge: "Преимущество казино",
  rtp: "Возврат игроку (RTP)", probabilities: "Вероятности исходов", symbol_probabilities: "Вероятности символов", zero_probability: "Вероятность зеро",
  version: "Версия правил", id: "Номер", game: "Игра", status: "Статус", user: "Участник", actor: "Кто изменил", wallet: "Кошелёк",
  stake: "Ставка", payout: "Полная выплата", profit: "Чистый результат", amount: "Сумма", balance_after: "Баланс после операции",
  note: "Комментарий", result: "Результат", rules: "Правила", details: "Подробности", action: "Действие", kind: "Тип", created_at: "Время",
  character: "Персонаж", character_name: "Персонаж", total: "Итого", dice: "Кости", choice: "Выбор", standard_index: "Номер стандартного эффекта",
  mechanic_type: "Тип механики", parameters: "Параметры", description: "Описание", title: "Название", player: "Игрок", dealer: "Дилер", rank: "Достоинство", suit: "Масть",
};
const values: Record<string, string> = { push: "Вернуть ставку", lose: "Проигрыш", active: "Активно", completed: "Завершено", heads: "Орёл", tails: "Решка", initial: "Начисление при вступлении", adjustment: "Корректировка", payout: "Выигрыш", stake: "Ставка" };
export const labelFor = (key: string) => names[key] || key.replaceAll("_", " ");

export function Group({ title, hint, children }: { title: string; hint?: string; children: ReactNode }) {
  return <fieldset className="settings-group"><legend>{title}</legend>{hint && <p className="settings-hint">{hint}</p>}{children}</fieldset>;
}
export function Toggle({ label, checked, onChange }: { label: string; checked: boolean; onChange: (value: boolean) => void }) {
  return <label className="setting-toggle"><span>{label}</span><input type="checkbox" checked={checked} onChange={e => onChange(e.target.checked)} /></label>;
}
export function NumberField({ label, value, onChange, max = 1000, min = 0, step = "any", hint }: { label: string; value: number | string; onChange: (value: number | string) => void; max?: number; min?: number; step?: number | string; hint?: string }) {
  return <Field label={label} hint={hint}><input type="number" required min={min} max={max} step={step} value={value ?? ""} onChange={e => onChange(e.target.value === "" ? "" : Number(e.target.value))} /></Field>;
}

export const campaignDefaults: Json = { edition: "5e-2024", effect_limit: 1, quest_limit: 2, casino_enabled: true, initial_balance: 100, category_weights: { gift: 45, complication: 25, paradox: 30 } };
export function CampaignFields({ value, onChange, inherited }: { value: Json; onChange: (value: Json) => void; inherited?: Json }) {
  const effective = { ...campaignDefaults, ...inherited, ...value };
  const update = (key: string, next: unknown) => onChange({ ...value, [key]: next });
  const wrap = (key: string, title: string, control: ReactNode) => <div className="setting-block" key={key}>
    {inherited && <Toggle label={`Свои настройки: ${title.toLowerCase()}`} checked={Object.hasOwn(value, key)} onChange={enabled => {
      const next = { ...value }; if (enabled) next[key] = effective[key]; else delete next[key]; onChange(next);
    }} />}
    <fieldset disabled={!!inherited && !Object.hasOwn(value, key)} className="setting-control">{control}</fieldset>
  </div>;
  const weights = effective.category_weights;
  const sum = Object.values(weights).reduce<number>((total, weight) => total + Number(weight), 0);
  return <>
    {inherited && <p className="settings-hint">По умолчанию действуют правила кампании. Включите только те настройки, которые хотите изменить для этой встречи.</p>}
    <Group title="Правила и доступ">
      {wrap("edition", "Редакция правил", <Field label="Редакция правил"><select value={effective.edition} onChange={e => update("edition", e.target.value)}><option value="5e-2014">D&D 5e · 2014</option><option value="5e-2024">D&D 5e · 2024</option><option value="custom">Свои правила</option></select></Field>)}
      {wrap("casino_enabled", "Казино", <Toggle label="Казино доступно участникам" checked={effective.casino_enabled} onChange={v => update("casino_enabled", v)} />)}
    </Group>
    <Group title="Лимиты и жетоны" hint="Лимиты действуют на одного персонажа за сессию. Ноль отключает выдачу. Начальный баланс начисляется только новым кошелькам.">
      <div className="form-grid">{[["effect_limit", "Эффектов за сессию", 10], ["quest_limit", "Квестов за сессию", 10], ...(!inherited ? [["initial_balance", "Начальный баланс, ST", 1000000]] : [])].map(([key, title, max]) => wrap(String(key), String(title), <NumberField label={String(title)} value={effective[key]} max={Number(max)} step={1} onChange={v => update(String(key), v)} />))}</div>
    </Group>
    <Group title="Вероятности категорий" hint="Задайте относительные веса. Шансы пересчитываются пропорционально среди доступных категорий.">
      {wrap("category_weights", "Веса категорий", <div className="form-grid">{Object.entries(categoryNames).map(([key, title]) => <NumberField key={key} label={title} value={weights[key]} max={10000} step={1} hint={`Доля: ${sum > 0 ? (Number(weights[key]) / sum * 100).toLocaleString("ru-RU", { maximumFractionDigits: 1 }) : 0}%`} onChange={v => update("category_weights", { ...weights, [key]: v })} />)}</div>)}
      {sum <= 0 && <p role="alert" className="form-warning">Хотя бы один вес должен быть больше нуля.</p>}
    </Group>
  </>;
}

export function CasinoFields({ game, value, onChange }: { game: string; value: Json; onChange: (value: Json) => void }) {
  const set = (key: string, next: unknown) => onChange({ ...value, [key]: next });
  const number = (key: string, max = 1000, label = labelFor(key)) => <NumberField label={label} value={value[key]} max={max} onChange={v => set(key, v)} />;
  const payouts = (key: string) => <div className="form-grid">{Object.entries(value[key] || {}).map(([name, amount]) => <NumberField key={name} label={/^\d+$/.test(name) ? `Сумма ${name}` : game === "roulette" && name === "low" ? "От 1 до 18" : game === "roulette" && name === "high" ? "От 19 до 36" : labelFor(name)} value={amount as number} onChange={v => set(key, { ...value[key], [name]: v })} />)}</div>;
  return <>
    <p className="settings-hint">Полная выплата включает ставку: при ставке 10 ST и множителе 2 вы получите 20 ST, чистая прибыль — 10 ST.</p>
    {(game === "roulette" || game === "dice") && <Group title="Множители выплат">{payouts("payouts")}</Group>}
    {game === "dice" && <Group title="Точная сумма двух костей"><Toggle label="Разрешить ставки на точную сумму" checked={value.exact_enabled} onChange={v => set("exact_enabled", v)} /><fieldset className="setting-control" disabled={!value.exact_enabled}>{payouts("exact_payouts")}</fieldset></Group>}
    {game === "coin" && <Group title="Выплата за верную сторону">{number("multiplier")}</Group>}
    {game === "blackjack" && <Group title="Правила дилера и Blackjack">{number("blackjack_profit", 10, "Прибыль за Blackjack на 1 ST ставки")}<Toggle label="Дилер берёт карту на мягких 17" checked={value.hit_soft_17} onChange={v => set("hit_soft_17", v)} /></Group>}
    {game === "higher-lower" && <Group title="Карточные правила"><p>Туз старше короля. Шансы рассчитываются сервером по оставшейся колоде.</p><Field label="При равенстве карт"><select value={value.tie} onChange={e => set("tie", e.target.value)}><option value="push">Вернуть ставку</option><option value="lose">Проигрыш</option></select></Field><NumberField label="Преимущество казино, %" value={value.edge === "" ? "" : Number((value.edge * 100).toFixed(6))} max={25} onChange={v => set("edge", v === "" ? "" : Number(v) / 100)} /></Group>}
    {(game === "slots" || game === "lucky-wheel") && (() => {
      const key = game === "slots" ? "symbols" : "sectors", items: Json[] = value[key];
      const minimum = game === "slots" ? 2 : 8;
      const total = items.reduce((sum, item) => sum + (item.active === false ? 0 : Number(item.weight)), 0);
      const change = (i: number, field: string, next: unknown) => set(key, items.map((item, index) => index === i ? { ...item, [field]: next } : item));
      return <Group title={game === "slots" ? "Символы барабанов" : "Секторы колеса"} hint={`От ${minimum} до 12. Вероятность зависит от веса, а не от размера сектора.`}>
        {items.map((item, i) => <div className="settings-row" key={i}>
          <div className="section-title"><strong>{game === "slots" ? "Символ" : "Сектор"} {i + 1}</strong><Button type="button" variant="ghost" aria-label={`Убрать ${game === "slots" ? "символ" : "сектор"} ${i + 1}`} disabled={items.length <= minimum} onClick={() => set(key, items.filter((_, index) => index !== i))}><X size={16} /></Button></div>
          <div className="form-grid"><Field label="Название"><input required maxLength={game === "slots" ? 12 : 40} value={item.label} onChange={e => change(i, "label", e.target.value)} /></Field><NumberField label="Вес" value={item.weight} max={1000000} step={1} onChange={v => change(i, "weight", v)} /><NumberField label="Множитель выплаты" value={item.multiplier} onChange={v => change(i, "multiplier", v)} /></div>
          {game === "lucky-wheel" && <div className="form-grid"><Field label="Цвет сектора"><input type="color" value={item.color} onChange={e => change(i, "color", e.target.value)} /></Field><Toggle label="Сектор участвует в игре" checked={item.active} onChange={v => change(i, "active", v)} /></div>}
          <small>Вероятность {item.active === false || total <= 0 ? "0" : (Number(item.weight) / total * 100).toLocaleString("ru-RU", { maximumFractionDigits: 2 })}%</small>
        </div>)}
        <Button type="button" variant="secondary" disabled={items.length >= 12} onClick={() => set(key, [...items, { label: game === "slots" ? "★" : "Новый сектор", weight: 10, multiplier: 1, ...(game === "lucky-wheel" ? { color: "#695cf5", active: true } : {}) }])}><Plus size={16} />Добавить {game === "slots" ? "символ" : "сектор"}</Button>
        {total <= 0 && <p role="alert" className="form-warning">Сумма весов включённых исходов должна быть больше нуля.</p>}
        {game === "slots" && number("pair_multiplier")}
      </Group>;
    })()}
  </>;
}

export function DataDetails({ value, probability = false, game, field }: { value: unknown; probability?: boolean; game?: string; field?: string }) {
  if (value == null) return <span className="muted">Не задано</span>;
  if (typeof value === "boolean") return <span>{value ? "Да" : "Нет"}</span>;
  if (typeof value === "number") return <span>{(probability ? value * 100 : value).toLocaleString("ru-RU", { maximumFractionDigits: probability ? 2 : 4 })}{probability ? "%" : ""}</span>;
  if (typeof value === "string") {
    const translated = value === "high" && field === "ace" ? "Старше короля" : ["high", "low"].includes(value) && game === "dice" ? value === "high" ? "Больше 7" : "Меньше 7" : ["high", "low"].includes(value) && game === "roulette" ? value === "high" ? "19–36" : "1–18" : values[value] || value;
    return <span className="detail-text">{translated}</span>;
  }
  const entries = Object.entries(value);
  if (!entries.length) return <span className="muted">Нет записей</span>;
  const contextGame = (value as Json).game || game;
  return <dl className="data-details">{entries.map(([key, item]) => <div key={key}><dt>{Array.isArray(value) ? `№ ${Number(key) + 1}` : contextGame === "roulette" && key === "high" ? "19–36" : contextGame === "roulette" && key === "low" ? "1–18" : labelFor(key)}</dt><dd><DataDetails value={item} field={key} game={contextGame} probability={probability || ["rtp", "probabilities", "symbol_probabilities", "zero_probability"].includes(key)} /></dd></div>)}</dl>;
}

export function GameSummary({ game, rules, math }: { game: string; rules: Json; math: Json }) {
  const percent = (n: number) => `${(n * 100).toLocaleString("ru-RU", { maximumFractionDigits: 2 })}%`;
  const rows: { name: string; payout: string; probability?: number; rtp?: number }[] = [];
  if (game === "dice" || game === "roulette") {
    for (const [key, payout] of Object.entries(rules.payouts)) rows.push({ name: game === "roulette" && key === "low" ? "1–18" : game === "roulette" && key === "high" ? "19–36" : labelFor(key), payout: `×${payout}`, probability: game === "dice" ? (key === "seven" ? 6 : 15) / 36 : (key === "number" ? 1 : key === "dozen" ? 12 : 18) / 37, rtp: math?.rtp?.[key] });
    if (game === "dice" && rules.exact_enabled) for (const [key, payout] of Object.entries(rules.exact_payouts)) rows.push({ name: `Сумма ${key}`, payout: `×${payout}`, probability: math?.probabilities?.[key], rtp: math?.rtp?.[key] });
  } else if (game === "coin") rows.push({ name: "Орёл / решка", payout: `×${rules.multiplier}`, probability: .5, rtp: math?.rtp });
  else if (game === "slots" || game === "lucky-wheel") {
    const items: Json[] = game === "slots" ? rules.symbols : rules.sectors.filter((s: Json) => s.active);
    items.forEach((item, i) => rows.push({ name: item.label, payout: `×${item.multiplier}`, probability: (game === "slots" ? math?.symbol_probabilities : math?.probabilities)?.[i] }));
  }
  return <div className="game-summary">
    {!!rows.length && <div className="table-wrap"><table><caption>{game === "slots" ? "Вероятность символа на одном барабане. Множитель выплачивается за три одинаковых." : "Полная выплата включает ставку."}</caption><thead><tr><th>Исход</th><th>Выплата</th><th>Шанс</th>{["roulette", "dice", "coin"].includes(game) && <th>RTP</th>}</tr></thead><tbody>{rows.map((row, i) => <tr key={i}><th scope="row">{row.name}</th><td>{row.payout}</td><td>{row.probability == null ? "—" : percent(row.probability)}</td>{["roulette", "dice", "coin"].includes(game) && <td>{row.rtp == null ? "—" : percent(row.rtp)}</td>}</tr>)}</tbody></table></div>}
    {game === "slots" && <p>Выплата за пару: ×{rules.pair_multiplier}.</p>}
    {game === "blackjack" && <p>Обычная победа: ×2. Blackjack: ×{1 + Number(rules.blackjack_profit)}. Ничья: возврат ставки. Дилер {rules.hit_soft_17 ? "берёт карту" : "останавливается"} на мягких 17. RTP зависит от стратегии игрока.</p>}
    {game === "higher-lower" && <p>Туз старше короля. Равенство: {rules.tie === "push" ? "возврат ставки" : "проигрыш"}. Преимущество казино: {percent(rules.edge)}. Шансы и выплаты рассчитываются для открытой карты по оставшимся 51 картам.</p>}
    {typeof math?.rtp === "number" && !["coin"].includes(game) && <p><strong>Общий возврат игроку (RTP): {percent(math.rtp)}</strong></p>}
    {game === "lucky-wheel" && <p>Отключённые секторы не участвуют. Размеры секторов на экране одинаковы; шансы определяют веса.</p>}
  </div>;
}

// Custom effect parameters are preserved and edited by type, without a text parser.
const parameterTypes = { text: "Текст", number: "Число", boolean: "Переключатель", object: "Группа", array: "Список", empty: "Не задано" };
const emptyParameter = (type: string) => type === "number" ? 0 : type === "boolean" ? false : type === "object" ? {} : type === "array" ? [] : type === "empty" ? null : "";
const parameterType = (value: unknown) => value == null ? "empty" : Array.isArray(value) ? "array" : typeof value === "string" ? "text" : typeof value;

function ParameterNumber({ value, label, onChange }: { value: number; label: string; onChange: (value: number) => void }) {
  const [draft, setDraft] = useState(String(value));
  useEffect(() => setDraft(String(value)), [value]);
  return <Field label={label}><input type="number" step="any" required value={draft} onChange={e => { setDraft(e.target.value); if (e.target.value !== "" && Number.isFinite(e.target.valueAsNumber)) onChange(e.target.valueAsNumber); }} /></Field>;
}

export function ParameterEditor({ value, onChange, label = "Параметры" }: { value: unknown; onChange: (value: any) => void; label?: string }) {
  const [key, setKey] = useState("");
  const [type, setType] = useState("text");
  if (typeof value === "boolean") return <Toggle label={label} checked={value} onChange={onChange} />;
  if (typeof value === "number") return <ParameterNumber value={value} label={label} onChange={onChange} />;
  if (typeof value === "string") return <Field label={label}><input value={value} onChange={e => onChange(e.target.value)} /></Field>;
  if (value == null) return <p className="muted">Не задано</p>;
  const array = Array.isArray(value);
  const update = (name: string, next: unknown) => onChange(array ? value.map((v: unknown, i: number) => i === Number(name) ? next : v) : { ...value, [name]: next });
  return <div className="parameter-editor">{Object.entries(value).map(([name, item]) => {
    const title = array ? `Элемент ${Number(name) + 1}` : labelFor(name);
    const path = `${label} / ${title}`;
    return <fieldset key={name} className="settings-row setting-control"><legend>{title}</legend>
      <div className="parameter-add"><Field label={`Тип: ${path}`}><select value={parameterType(item)} onChange={e => update(name, emptyParameter(e.target.value))}>{Object.entries(parameterTypes).map(([id, title]) => <option key={id} value={id}>{title}</option>)}</select></Field><Button type="button" variant="ghost" aria-label={`Убрать параметр ${path}`} onClick={() => { if (array) onChange(value.filter((_: unknown, i: number) => i !== Number(name))); else { const next: Json = { ...value }; delete next[name]; onChange(next); } }}><X size={16} />Убрать</Button></div>
      <ParameterEditor key={parameterType(item)} value={item} label={path} onChange={next => update(name, next)} />
    </fieldset>;
  })}
    <div className="parameter-add">{!array && <Field label={`Название параметра: ${label}`}><input value={key} onChange={e => setKey(e.target.value)} /></Field>}<Field label={`Тип нового значения: ${label}`}><select value={type} onChange={e => setType(e.target.value)}>{Object.entries(parameterTypes).map(([id, title]) => <option key={id} value={id}>{title}</option>)}</select></Field><Button type="button" variant="secondary" disabled={!array && (!key.trim() || Object.hasOwn(value as object, key.trim()))} onClick={() => { const next = emptyParameter(type); onChange(array ? [...value, next] : { ...value, [key.trim()]: next }); setKey(""); }}>Добавить параметр</Button></div>
  </div>;
}
