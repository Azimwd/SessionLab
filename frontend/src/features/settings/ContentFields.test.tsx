import { useState } from "react";
import { afterEach, expect, it, vi } from "vitest";
import { cleanup, fireEvent, render, screen } from "@testing-library/react";
import { ContentFields } from "../../pages/DM";
import type { Json } from "../../api/client";

afterEach(cleanup);

it.each(["effects", "quests"])("restores archived %s and submits the restored state", kind => {
  const save = vi.fn();
  function Harness() {
    const [value, setValue] = useState<Json>({ title: "Архивная карточка", description: "Описание", archived: true, active: false, category: kind === "effects" ? "gift" : "Отыгрыш", difficulty: "normal", reward: 10, rarity: "common", weight: 100, use_limit: 1, mechanic_type: "narrative", parameters: {} });
    return <form onSubmit={e => { e.preventDefault(); save(value); }}><ContentFields kind={kind} value={value} onChange={setValue} /><button>Сохранить</button></form>;
  }
  render(<Harness />);
  fireEvent.click(screen.getByRole("button", { name: "Восстановить карточку" }));
  expect(save).not.toHaveBeenCalled();
  expect(screen.getByRole("checkbox", { name: "Доступно для выдачи" })).toBeChecked();
  fireEvent.click(screen.getByRole("button", { name: "Сохранить" }));
  expect(save).toHaveBeenCalledWith(expect.objectContaining({ archived: false, active: true }));
});
