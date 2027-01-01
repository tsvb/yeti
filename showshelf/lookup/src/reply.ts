// The reply in docs/LOOKUP.md: the shape the model must return, and the checks on what it did return.
import type { ShowRequest } from "./request.ts";

export type Basis = "stated" | "guess";
/** `known`: the text states the venue, and the town was known from it. */
export type PlaceBasis = Basis | "known";
export type Fact = { value: string; basis: Basis; quote: string };
export type Place = { venue: string | null; city: string | null; region: string | null; country: string | null; basis: PlaceBasis; quote: string };
/** A song the text has no name for has no title. */
export type Song = { file: number; title: string | null; basis: Basis; quote: string };
/** One of several shows among the files. Its songs stand in the one list for all files. */
export type Show = { files: number[]; band: Fact | null; date: Fact | null; place: Place | null; showOfDay: "early" | "late" | null };
export type Answer = {
  band: Fact | null; date: Fact | null; place: Place | null; songs: Song[] | null; order: number[] | null;
  contains: "oneShow" | "severalShows" | "notAShow";
  /** With `severalShows`: every file in exactly one of them. */
  shows: Show[] | null;
};

const kinds = ["oneShow", "severalShows", "notAShow"] as const;
const exact = (properties: Record<string, object>) =>
  ({ type: "object", properties, required: Object.keys(properties), additionalProperties: false });
const orNull = (schema: object) => ({ anyOf: [schema, { type: "null" }] });
const text = { type: "string" }, textOrNull = { type: ["string", "null"] };
const basis = { type: "string", enum: ["stated", "guess"] };
const placeBasis = { type: "string", enum: ["stated", "known", "guess"] };
const fact = orNull(exact({ value: text, basis, quote: text }));
const place = orNull(exact({ venue: textOrNull, city: textOrNull, region: textOrNull, country: textOrNull, basis: placeBasis, quote: text }));
const times = ["early", "late"] as const;
const numbers = { type: "array", items: { type: "integer" } };

/** What the model fills in. `version` and `allowance` are the service's own. */
export const answerSchema = exact({
  contains: { type: "string", enum: [...kinds] },
  band: fact,
  date: fact,
  place,
  songs: orNull({ type: "array", items: exact({ file: { type: "integer" }, title: textOrNull, basis, quote: text }) }),
  // Empty rather than null: older models, which a refused request can go to, take no schema with more than 16 unions.
  order: numbers,
  shows: { type: "array", items: exact({ files: numbers, band: fact, date: fact, place, showOfDay: { enum: [...times, null] } }) },
});

/** The reply does not have the agreed shape. Worth one more try. */
export class ShapeError extends Error {}

const max = { name: 200, title: 2000, quote: 500, shows: 12 };
const hidden = /[\p{Cc}\p{Cs}\u2028\u2029\u200b\u200e\u200f\u202a-\u202e\u2060-\u2069\ufeff]/u;
const clean = (s: string, limit: number) => {
  const t = s.trim();
  return t && t.length <= limit && !hidden.test(t) ? t : null;
};
/** A whole title: "鶴". A single letter would be found anywhere. */
const oneWord = /^[\p{Script=Han}\p{Script=Hangul}]$/u;
/** As the app compares quotes: ignoring case and spacing. */
const squash = (s: string) => s.toLowerCase().replace(/[\s\p{Cc}\u200b-\u200f\u202a-\u202e\u2060-\u2069\ufeff]+/gu, "");

function shape(ok: unknown): asserts ok { if (!ok) throw new ShapeError("reply shape"); }
function fields(v: unknown, names: string[]): Record<string, unknown> {
  shape(typeof v === "object" && v !== null && !Array.isArray(v));
  shape(Object.keys(v).length === names.length && names.every((n) => Object.hasOwn(v, n)));
  return v as Record<string, unknown>;
}

/**
 * Checks a parsed reply against the request it answers. The wrong shape throws. Within the right shape, a fact that
 * breaks a rule becomes `null` and a quote that was never sent makes its fact a guess; `dropped` counts both.
 */
export function checkAnswer(json: unknown, r: ShowRequest, now: Date): { answer: Answer; dropped: number } {
  let dropped = 0;
  // Neighbor folders are other shows, so a quote found only there is no evidence about this one.
  const sent = [
    ...r.folders, ...Object.values(r.sharedTags),
    ...r.files.flatMap((f) => [f.path, ...Object.values(f.tags)]),
    ...r.notes.flatMap((n) => [n.path, n.text]),
  ].map(squash);
  const wasSent = (quote: string) => { const q = squash(quote); return (q.length > 1 || oneWord.test(q)) && sent.some((s) => s.includes(q)); };

  const evidence = <B extends PlaceBasis>(f: Record<string, unknown>, kinds: readonly B[]): { basis: B | "guess"; quote: string } => {
    const basis = kinds.find((k) => k === f.basis);
    shape(basis && typeof f.quote === "string");
    const quote = clean(f.quote, max.quote) ?? "";
    if (quote && wasSent(quote)) return { basis, quote };
    if (basis !== "guess" || f.quote) dropped++;
    return { basis: "guess", quote: "" };
  };
  const said = ["stated", "guess"] as const;
  const drop = () => { dropped++; return null; };

  const factOf = (v: unknown, read: (s: string) => string | null): Fact | null => {
    if (v === null) return null;
    const f = fields(v, ["value", "basis", "quote"]);
    shape(typeof f.value === "string");
    const e = evidence(f, said), value = read(f.value);
    return value === null ? drop() : { value, ...e };
  };

  const placeOf = (v: unknown): Place | null => {
    if (v === null) return null;
    const p = fields(v, ["venue", "city", "region", "country", "basis", "quote"]);
    const part = (x: unknown) => {
      shape(x === null || typeof x === "string");
      return x === null ? null : clean(x, max.name) ?? drop();
    };
    const parts = { venue: part(p.venue), city: part(p.city), region: part(p.region), country: part(p.country) };
    const e = evidence(p, ["stated", "known", "guess"]);
    // Only a venue the text states can tell its town.
    if (e.basis === "known" && parts.venue === null) e.basis = "guess";
    return Object.values(parts).some((x) => x !== null) ? { ...parts, ...e } : null;
  };

  const everyFileOnce = (numbers: number[]) =>
    numbers.length === r.files.length && new Set(numbers).size === numbers.length &&
    numbers.every((n) => n >= 1 && n <= r.files.length);

  const songsOf = (v: unknown): Song[] | null => {
    if (v === null) return null;
    shape(Array.isArray(v));
    const songs = v.map((s) => {
      const f = fields(s, ["file", "title", "basis", "quote"]);
      shape(Number.isInteger(f.file) && (f.title === null || typeof f.title === "string"));
      if (f.title === null) return { file: f.file as number, title: null, basis: "guess" as const, quote: "" };
      return { file: f.file as number, title: clean(f.title, max.title) ?? "", ...evidence(f, said) };
    });
    if (!everyFileOnce(songs.map((s) => s.file)) || songs.some((s) => s.title === "")) return drop();
    if (songs.every((s) => s.title === null)) return null;
    return songs.sort((a, b) => a.file - b.file);
  };

  const orderOf = (v: unknown): number[] | null => {
    if (v === null) return null;
    shape(Array.isArray(v) && v.every((n) => Number.isInteger(n)));
    if (!v.length) return null;
    return everyFileOnce(v) ? v : drop();
  };

  const bandOf = (v: unknown) => factOf(v, (s) => clean(s, max.name));
  const dateOf = (v: unknown) => factOf(v, (s) => showDate(s, now));
  const showsOf = (v: unknown, isSeveral: boolean): Show[] | null => {
    if (v === null) return null;
    shape(Array.isArray(v));
    if (!v.length) return null;
    const shows = v.map((s): Show => {
      const f = fields(s, ["files", "band", "date", "place", "showOfDay"]);
      shape(Array.isArray(f.files) && f.files.every((n) => Number.isInteger(n)));
      const showOfDay = f.showOfDay === null ? null : times.find((t) => t === f.showOfDay);
      shape(showOfDay !== undefined);
      return { files: f.files as number[], band: bandOf(f.band), date: dateOf(f.date), place: placeOf(f.place), showOfDay };
    });
    const isWhole = shows.length >= 2 && shows.length <= max.shows && shows.every((s) => s.files.length) && everyFileOnce(shows.flatMap((s) => s.files));
    return isSeveral && isWhole ? shows : drop();
  };

  const a = fields(json, ["contains", "band", "date", "place", "songs", "order", "shows"]);
  const contains = kinds.find((k) => k === a.contains);
  shape(contains);
  const answer: Answer = {
    band: bandOf(a.band), date: dateOf(a.date),
    place: placeOf(a.place), songs: songsOf(a.songs), order: orderOf(a.order), contains,
    shows: showsOf(a.shows, contains === "severalShows"),
  };
  if (contains === "notAShow") Object.assign(answer, { band: null, date: null, place: null, songs: null, order: null, shows: null });
  return { answer, dropped };
}

/** "1991-11-02" or with "??" for an unknown month or day. Must be a real date that is not in the future. */
function showDate(s: string, now: Date): string | null {
  const m = /^(\d{4})-(\d\d|\?\?)-(\d\d|\?\?)$/.exec(s.trim());
  if (!m) return null;
  const known = (part: string) => (part === "??" ? 1 : Number(part));
  const year = Number(m[1]), month = known(m[2]!), day = known(m[3]!);
  const date = new Date(Date.UTC(year, month - 1, day));
  if (year < 1880 || date.getUTCMonth() !== month - 1 || date.getUTCDate() !== day) return null;
  // A day of grace: it is already tomorrow somewhere.
  return date.getTime() <= now.getTime() + 86_400_000 ? m[0] : null;
}
