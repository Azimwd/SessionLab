import { useState } from "react";
import { Plus, X } from "lucide-react";
import { useApp, useData } from "../../app";
import type { Json } from "../../api/client";
import { Button, Field, Loading, ErrorBox, Pagination } from "../../components/ui";
import { Group, NumberField, Toggle, categoryNames } from "./Fields";

export function PoolEditor({ value, onChange, busy, onSave }: { value: Json; onChange: (value: Json) => void; busy: boolean; onSave: () => void }) {
  const a = useApp();
  const [search, setSearch] = useState("");
  const [page, setPage] = useState(1);
  const [titles, setTitles] = useState<Record<number, string>>({});
  const data = useData<Json>(`/dm/effects/?campaign=${a.cid}&active=true&archived=false&page=${page}&search=${encodeURIComponent(search)}`);
  const entries: Json[] = value.entries || [];
  return <form onSubmit={e => { e.preventDefault(); onSave(); }}>
    <Field label="Название набора"><input required maxLength={120} value={value.name} onChange={e => onChange({ ...value, name: e.target.value })} /></Field>
    <Toggle label="Использовать набор при выдаче" checked={value.active} onChange={active => onChange({ ...value, active })} />
    <Group title={`Выбрано карточек: ${entries.length}`} hint="Вес определяет частоту выдачи. Нулевой вес исключает карточку из розыгрыша.">
      {entries.map((entry, i) => <div className="pool-entry" key={entry.effect_id}>
        <span>{titles[entry.effect_id] || data.data?.results?.find((row: Json) => row.id === entry.effect_id)?.title || `Карточка № ${entry.effect_id}`}</span>
        <NumberField label={`Вес карточки № ${entry.effect_id}`} value={entry.weight} max={1000000} step={1} onChange={weight => onChange({ ...value, entries: entries.map((row, index) => index === i ? { ...row, weight } : row) })} />
        <Button type="button" variant="ghost" aria-label={`Убрать карточку № ${entry.effect_id} из набора`} onClick={() => onChange({ ...value, entries: entries.filter((_, index) => index !== i) })}><X size={17} /></Button>
      </div>)}
      {!entries.length && <p>Найдите эффекты ниже и добавьте их в набор.</p>}
    </Group>
    <Group title="Добавить из библиотеки">
      <Field label="Поиск эффектов"><input type="search" placeholder="Название или описание…" value={search} onChange={e => { setSearch(e.target.value); setPage(1); }} /></Field>
      {data.isPending ? <Loading /> : data.error ? <ErrorBox error={data.error} retry={() => data.refetch()} /> : <>
        {data.data?.results?.map((row: Json) => <div className="pool-option" key={row.id}><div><strong>{row.title}</strong><small>{categoryNames[row.category] || row.category}</small></div><Button type="button" variant="secondary" disabled={entries.length >= 1000 || entries.some(entry => entry.effect_id === row.id)} onClick={() => { setTitles({ ...titles, [row.id]: row.title }); onChange({ ...value, entries: [...entries, { effect_id: row.id, weight: 100 }] }); }}><Plus size={15} />{entries.some(entry => entry.effect_id === row.id) ? "В наборе" : "Добавить"}</Button></div>)}
        {!data.data?.count && <p>Ничего не найдено. Измените запрос.</p>}
        <Pagination page={page} setPage={setPage} count={data.data?.count || 0} />
      </>}
    </Group>
    {value.active && !entries.some(entry => Number(entry.weight) > 0) && <p className="form-warning">В этом наборе пока нет карточек с положительным весом.</p>}
    <div className="form-actions"><Button disabled={busy}>{busy ? "Сохранение…" : "Сохранить набор"}</Button></div>
  </form>;
}
