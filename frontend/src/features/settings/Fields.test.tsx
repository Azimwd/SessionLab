import { useState } from "react";
import { afterEach, describe, expect, it, vi } from "vitest";
import { cleanup, fireEvent, render, screen } from "@testing-library/react";
import { CampaignFields, CasinoFields, DataDetails, GameSummary, ParameterEditor, campaignDefaults } from "./Fields";
import { localDateTime } from "./dates";

afterEach(() => { cleanup(); vi.restoreAllMocks(); });

describe("Campaign settings forms", () => {
  it("preserves inherited settings unless explicitly overridden", () => {
    let saved: Record<string, unknown> = {};
    function Harness() {
      const [value, setValue] = useState({});
      return <form onSubmit={e => { e.preventDefault(); saved = value; }}><CampaignFields value={value} inherited={{ ...campaignDefaults, effect_limit: 4 }} onChange={setValue} /><button>Сохранить</button></form>;
    }
    render(<Harness />);
    const limit = screen.getByRole("spinbutton", { name: "Эффектов за сессию" });
    expect(limit).toBeDisabled();
    expect(limit).toHaveValue(4);
    fireEvent.click(screen.getByRole("checkbox", { name: "Свои настройки: эффектов за сессию" }));
    fireEvent.change(limit, { target: { value: "3" } });
    fireEvent.click(screen.getByRole("button", { name: "Сохранить" }));
    expect(saved).toEqual({ effect_limit: 3 });
    fireEvent.click(screen.getByRole("checkbox", { name: "Свои настройки: эффектов за сессию" }));
    fireEvent.click(screen.getByRole("button", { name: "Сохранить" }));
    expect(saved).toEqual({});
  });

  it("edits category weights and warns when every weight is zero", () => {
    function Harness() { const [value, setValue] = useState(campaignDefaults); return <CampaignFields value={value} onChange={setValue} />; }
    render(<Harness />);
    for (const name of ["Дар", "Осложнение", "Парадокс"]) fireEvent.change(screen.getByRole("spinbutton", { name: new RegExp(`^${name}`) }), { target: { value: "0" } });
    expect(screen.getByRole("alert")).toHaveTextContent("Хотя бы один вес");
    expect(document.querySelector("textarea")).toBeNull();
  });

  it("converts stored UTC dates to local datetime input without changing the instant", () => {
    vi.spyOn(Date.prototype, "getTimezoneOffset").mockReturnValue(-300);
    expect(localDateTime("2026-12-30T15:30:00Z")).toBe("2026-12-30T20:30");
    expect(localDateTime(null)).toBe("");
    expect(localDateTime("invalid")).toBe("");
  });
});

describe("Casino controls", () => {
  it("edits dice payouts while preserving every exact outcome", () => {
    const initial = { exact_enabled: true, payouts: { low: 2.2, seven: 5.5, high: 2.2 }, exact_payouts: Object.fromEntries(Array.from({ length: 11 }, (_, i) => [i + 2, 2])) };
    const update = vi.fn();
    render(<CasinoFields game="dice" value={initial} onChange={update} />);
    fireEvent.change(screen.getByRole("spinbutton", { name: "Ровно 7" }), { target: { value: "6" } });
    expect(update).toHaveBeenLastCalledWith({ ...initial, payouts: { ...initial.payouts, seven: 6 } });
    expect(screen.getAllByRole("spinbutton")).toHaveLength(14);
    expect(document.querySelector("textarea")).toBeNull();
  });

  it("converts casino edge from percent to the existing API fraction", () => {
    const update = vi.fn();
    render(<CasinoFields game="higher-lower" value={{ ace: "high", tie: "push", edge: .05 }} onChange={update} />);
    fireEvent.change(screen.getByRole("spinbutton", { name: "Преимущество казино, %" }), { target: { value: "7.5" } });
    expect(update).toHaveBeenLastCalledWith({ ace: "high", tie: "push", edge: .075 });
  });

  it("publishes readable odds with no exact bets when disabled", () => {
    render(<GameSummary game="dice" rules={{ payouts: { low: 2.2, seven: 5.5, high: 2.2 }, exact_enabled: false, exact_payouts: { 2: 34 } }} math={{ rtp: { low: .9167, seven: .9167, high: .9167 } }} />);
    expect(screen.getByRole("table")).toBeInTheDocument();
    expect(screen.getByText("Ровно 7")).toBeInTheDocument();
    expect(screen.queryByText("Сумма 2")).toBeNull();
    expect(document.querySelector("pre")).toBeNull();
  });

  it("renders human-readable audit values", () => {
    render(<DataDetails value={{ stake: 10, payout: 19, details: { active: true } }} />);
    expect(screen.getByText("Ставка")).toBeInTheDocument();
    expect(screen.getByText("Полная выплата")).toBeInTheDocument();
    expect(screen.getByText("Да")).toBeInTheDocument();
    expect(document.querySelector("pre")).toBeNull();
  });

  it.each([["dice", "Больше 7"], ["roulette", "19–36"]])("labels high in the context of %s", (game, label) => {
    render(<DataDetails value={{ game, result: { choice: "high" } }} />);
    expect(screen.getByText(label)).toBeInTheDocument();
    expect(screen.queryByText("Старше короля")).toBeNull();
  });

  it("changes parameter types and removes a nested value without affecting siblings", () => {
    let saved: unknown;
    function Harness() { const [value, setValue] = useState({ count: 2, note: "Keep" }); saved = value; return <ParameterEditor value={value} onChange={setValue} />; }
    render(<Harness />);
    fireEvent.change(screen.getByRole("combobox", { name: "Тип: Параметры / count" }), { target: { value: "boolean" } });
    fireEvent.click(screen.getByRole("checkbox", { name: "Параметры / count" }));
    expect(saved).toEqual({ count: true, note: "Keep" });
    fireEvent.click(screen.getByRole("button", { name: "Убрать параметр Параметры / count" }));
    expect(saved).toEqual({ note: "Keep" });
  });

  it("keeps the displayed numeric array in sync after removing the first item", () => {
    function Harness() { const [value, setValue] = useState([10, 20]); return <ParameterEditor value={value} onChange={setValue} />; }
    render(<Harness />);
    fireEvent.change(screen.getByRole("spinbutton", { name: "Параметры / Элемент 1" }), { target: { value: "7" } });
    fireEvent.click(screen.getByRole("button", { name: "Убрать параметр Параметры / Элемент 1" }));
    expect(screen.getByRole("spinbutton", { name: "Параметры / Элемент 1" })).toHaveValue(20);
  });
});
