import assert from "node:assert/strict";
import { test } from "node:test";
import { answerSchema, checkAnswer, ShapeError } from "../src/reply.ts";
import { checkRequest } from "../src/request.ts";
import { sample } from "./help.ts";

export const good = () => ({
  contains: "oneShow",
  band: { value: "Marlow Kites", basis: "stated", quote: "Marlow Kites" },
  date: { value: "1991-11-02", basis: "stated", quote: "2 Nov 1991" },
  place: { venue: "Fennimore Hall", city: "Dunmore", region: null, country: null, basis: "stated", quote: "Fennimore Hall, Dunmore" },
  songs: [
    { file: 1, title: "Copper Wire", basis: "stated", quote: "Copper Wire" },
    { file: 2, title: "Slow Ferry > Lamplighter", basis: "stated", quote: "Slow Ferry > Lamplighter" },
    { file: 3, title: "Tin Roof Waltz", basis: "stated", quote: "Tin Roof Waltz" },
  ],
  order: [1, 2, 3],
  shows: null,
});
const now = new Date("2026-12-31T12:00:00Z");
const check = (f: (a: any) => void) => { const a: any = good(); f(a); return checkAnswer(a, checkRequest(sample()), now); };

test("a good reply passes unchanged", () => {
  const { answer, dropped } = check(() => {});
  assert.deepEqual(answer, good());
  assert.equal(dropped, 0);
});

test("a quote that was not sent makes the fact a guess with no quote", () => {
  for (const quote of ["Marlow Kites live", "", "M", "mk91-11-01", "Marlow\u0007Kites", "x".repeat(600)]) {
    const { answer, dropped } = check((a) => { a.band.quote = quote; });
    assert.deepEqual(answer.band, { value: "Marlow Kites", basis: "guess", quote: "" }, quote);
    assert.equal(dropped, 1);
  }
  assert.equal(check((a) => { a.band.quote = "marlow  KITES"; }).answer.band?.basis, "stated", "case and spacing do not matter");
  assert.equal(check((a) => { a.band.basis = "guess"; a.band.quote = ""; }).dropped, 0, "a guess needs no quote");
});

test("one character can be a whole title", () => {
  const r = sample(); r.files[2].path = "03 鶴.flac";
  const a: any = good(); a.songs[2] = { file: 3, title: "鶴", basis: "stated", quote: "鶴" }; a.songs[0].quote = "C";
  const { songs } = checkAnswer(a, checkRequest(r), now).answer;
  assert.deepEqual([songs?.[2]?.basis, songs?.[0]?.basis], ["stated", "guess"]);
});

test("every file is named once or there are no songs, and the same for the order", () => {
  const broken: ((a: any) => void)[] = [
    (a) => a.songs.pop(), (a) => { a.songs[2].file = 2; }, (a) => { a.songs[2].file = 4; }, (a) => { a.songs[2].file = 0; },
    (a) => a.songs.push({ ...a.songs[0] }), (a) => { a.songs[1].title = " "; }, (a) => { a.songs[1].title = "a\u0000b"; }, (a) => { a.songs[1].title = "x".repeat(2001); },
  ];
  for (const f of broken) { const { answer } = check(f); assert.equal(answer.songs, null, String(f)); assert.ok(answer.band); }
  for (const order of [[1, 2], [1, 2, 2], [1, 2, 4], []]) assert.equal(check((a) => { a.order = order; }).answer.order, null);
  assert.deepEqual(check((a) => { a.order = [3, 1, 2]; }).answer.order, [3, 1, 2]);
  assert.deepEqual(check((a) => a.songs.reverse()).answer.songs?.map((s) => s.file), [1, 2, 3]);
});

test("a town may be known from a stated venue, and from nothing else", () => {
  const place = (f: (p: any) => void) => check((a) => { a.place.basis = "known"; f(a.place); }).answer.place;
  assert.deepEqual(place((p) => { p.quote = "Fennimore Hall"; }), { ...good().place, basis: "known", quote: "Fennimore Hall" });
  assert.equal(place((p) => { p.quote = "Harbor Tent"; })?.basis, "guess", "a venue nobody wrote");
  assert.equal(place((p) => { p.venue = null; })?.basis, "guess", "a town with no venue");
  for (const f of [(a: any) => { a.band.basis = "known"; }, (a: any) => { a.date.basis = "known"; }, (a: any) => { a.songs[0].basis = "known"; }]) assert.throws(() => check(f), ShapeError);
});

test("a song without a name leaves the others", () => {
  const { answer, dropped } = check((a) => { a.songs[1] = { file: 2, title: null, basis: "stated", quote: "Slow Ferry" }; });
  assert.deepEqual(answer.songs, [good().songs[0], { file: 2, title: null, basis: "guess", quote: "" }, good().songs[2]]);
  assert.equal(dropped, 0);
  const one = check((a) => { for (const n of [1, 2]) a.songs[n] = { file: n + 1, title: null, basis: "guess", quote: "" }; });
  assert.deepEqual([one.answer.songs?.map((s) => s.title), one.dropped], [["Copper Wire", null, null], 0], "one disc lines up, the rest does not");
  assert.equal(check((a) => { for (const s of a.songs) s.title = null; }).answer.songs, null, "no name at all is no list");
});

test("only a real, past date in the agreed form is kept", () => {
  const date = (value: string) => check((a) => { a.date.value = value; }).answer.date?.value ?? null;
  for (const ok of ["1991-11-02", "1991-11-??", "1991-??-??", "1992-02-29", "2026-12-31"]) assert.equal(date(ok), ok);
  for (const no of ["1991-02-30", "1991-13-01", "1991-00-01", "????-11-02", "Nov 2 1991", "1991-11-2", "2027-06-01", "0991-11-02", "", "1991-11-02\n<b>"]) assert.equal(date(no), null, no);
});

test("control characters, overlong and empty values are not passed on", () => {
  for (const v of ["a\u001bb", "a\u202eb", "x".repeat(201), "  "]) {
    assert.equal(check((a) => { a.band.value = v; }).answer.band, null);
    assert.equal(check((a) => { a.place.city = v; }).answer.place?.city, null);
  }
  assert.equal(check((a) => { a.place.venue = null; a.place.city = null; }).answer.place, null);
});

test("something that is not a show carries no facts", () => {
  assert.deepEqual(check((a) => { a.contains = "notAShow"; }).answer, { contains: "notAShow", band: null, date: null, place: null, songs: null, order: null, shows: null });
});

const two = (f: (shows: any[]) => void = () => {}) => check((a) => {
  const { band, date, place } = good();
  a.contains = "severalShows"; a.band = null;
  a.shows = [{ files: [1, 2], band, date, place, showOfDay: "early" }, { files: [3], band: { value: "Paper Lanterns", basis: "guess", quote: "" }, date, place: null, showOfDay: null }];
  f(a.shows);
});

test("several shows are passed on when every file is in exactly one", () => {
  const { answer, dropped } = two();
  assert.deepEqual([answer.shows?.map((s) => s.files), answer.shows?.[0]?.band?.value, answer.shows?.[0]?.showOfDay, answer.songs?.length, dropped], [[[1, 2], [3]], "Marlow Kites", "early", 3, 0]);
  const broken: ((s: any[]) => void)[] = [
    (s) => { s[1].files = [2, 3]; }, (s) => { s[0].files = [1]; }, (s) => { s[1].files = [4]; }, (s) => { s[1].files = []; }, (s) => { s.pop(); s[0].files = [1, 2, 3]; },
    (s) => s.push({ ...s[1], files: [] }), (s) => { for (let n = 0; n < 11; n++) s.push({ ...s[1], files: [n + 4] }); },
  ];
  for (const f of broken) { const r = two(f); assert.equal(r.answer.shows, null, String(f)); assert.equal(r.answer.contains, "severalShows"); assert.ok(r.dropped > 0); }
  assert.deepEqual([check((a) => { a.shows = []; a.order = []; }).answer.shows, check((a) => { a.shows = []; a.order = []; }).dropped], [null, 0], "empty says nothing");
  assert.equal(check((a) => { a.shows = [{ files: [1], band: null, date: null, place: null, showOfDay: null }, { files: [2, 3], band: null, date: null, place: null, showOfDay: null }]; }).answer.shows, null, "only with severalShows");
});

test("each show's facts are checked like any other", () => {
  const first = (f: (s: any) => void) => two((s) => f(s[0])).answer.shows?.[0];
  assert.deepEqual(first((s) => { s.band.quote = "never sent"; })?.band, { value: "Marlow Kites", basis: "guess", quote: "" });
  assert.equal(first((s) => { s.date.value = "1991-02-30"; })?.date, null);
  for (const f of [(s: any[]) => { s[0].showOfDay = "noon"; }, (s: any[]) => { delete s[0].place; }, (s: any[]) => { s[0].files = ["1"]; }, (s: any[]) => { s[0].songs = null; }]) assert.throws(() => two(f), ShapeError);
});

test("the schema stays within the limit on unions", () => {
  const count = (v: unknown): number => typeof v !== "object" || v === null ? 0
    : (("anyOf" in v || ("type" in v && Array.isArray(v.type))) ? 1 : 0) + Object.values(v).reduce((n: number, x) => n + count(x), 0);
  assert.ok(count(answerSchema) <= 16, String(count(answerSchema)));
});

test("the wrong shape is an error, not a partial answer", () => {
  const wrong: ((a: any) => void)[] = [
    (a) => { delete a.order; }, (a) => { a.extra = 1; }, (a) => { a.contains = "maybe"; }, (a) => { a.band = "Marlow Kites"; }, (a) => { a.band.basis = "sure"; },
    (a) => { a.date.value = 1991; }, (a) => { a.date.quote = null; }, (a) => { a.songs = {}; }, (a) => { a.songs[0].file = "1"; }, (a) => { a.order = ["1"]; }, (a) => { delete a.place.country; },
  ];
  for (const f of wrong) assert.throws(() => check(f), ShapeError, String(f));
  for (const v of [null, [], "x"]) assert.throws(() => checkAnswer(v, checkRequest(sample()), now), ShapeError);
});
