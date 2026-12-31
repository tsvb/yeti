// The request in docs/LOOKUP.md, checked strictly: anything the contract does not name is refused,
// so an app that sends more than the customer agreed to fails instead of leaking it.

export const maxBytes = 200 * 1024;
export const limits = {
  files: 400, folders: 400, nearby: 12, notes: 50,
  name: 1024, tags: 40, tagName: 64, tag: 24 * 1024,
  // Notes are cut by the app at 24 KB each and 60 KB together.
  note: 24 * 1024, allNotes: 60 * 1024,
};
export const topics = ["band", "date", "venue", "songs", "order", "duplicate", "grouping"] as const;

export type Tags = Record<string, string>;
export type AudioFile = { n: number; path: string; seconds?: number; tags: Tags };
export type Note = { path: string; text: string; cut: boolean };
export type ShowRequest = {
  folders: string[]; nearby: string[]; sharedTags: Tags;
  files: AudioFile[]; notes: Note[]; asking: (typeof topics)[number][];
};

/** `code` is the contract's error code. The message names the field, never its content. */
export class RequestError extends Error {
  code: "badRequest" | "tooLarge";
  constructor(code: "badRequest" | "tooLarge", message: string) { super(message); this.code = code; }
}

const bad = (what: string) => new RequestError("badRequest", what);
const large = (what: string) => new RequestError("tooLarge", what);
const bytes = (s: string) => Buffer.byteLength(s, "utf8");

function object(v: unknown, what: string, known?: string[]): Record<string, unknown> {
  if (typeof v !== "object" || v === null || Array.isArray(v)) throw bad(`${what} is not an object`);
  if (known && Object.keys(v).some((k) => !known.includes(k))) throw bad(`${what} has an unknown field`);
  return v as Record<string, unknown>;
}

function string(v: unknown, what: string, max: number): string {
  if (typeof v !== "string") throw bad(`${what} is not text`);
  if (bytes(v) > max) throw large(what);
  return v;
}

function array(v: unknown, what: string, max: number): unknown[] {
  if (!Array.isArray(v)) throw bad(`${what} is not a list`);
  if (v.length > max) throw large(what);
  return v;
}

function tags(v: unknown, what: string): Tags {
  if (v === undefined) return {};
  const entries = Object.entries(object(v, what));
  if (entries.length > limits.tags) throw large(what);
  // No prototype, so a tag called "__proto__" is only a tag.
  const out: Tags = Object.create(null);
  for (const [k, value] of entries) out[string(k, `${what} name`, limits.tagName)] = string(value, what, limits.tag);
  return out;
}

export function checkRequest(json: unknown): ShowRequest {
  const r = object(json, "request", ["version", "folders", "nearby", "sharedTags", "files", "notes", "asking"]);
  if (r.version !== 1) throw bad("version");

  const names = (v: unknown, what: string, max: number) =>
    v === undefined ? [] : array(v, what, max).map((s) => string(s, what, limits.name));

  const files = array(r.files, "files", limits.files).map((v, i): AudioFile => {
    const f = object(v, "file", ["n", "path", "seconds", "tags"]);
    if (f.n !== i + 1) throw bad("file numbers must run from 1");
    const file: AudioFile = { n: i + 1, path: string(f.path, "file path", limits.name), tags: tags(f.tags, "file tags") };
    if (!file.path) throw bad("file path is empty");
    if (f.seconds !== undefined && f.seconds !== null) {
      if (typeof f.seconds !== "number" || !Number.isFinite(f.seconds) || f.seconds < 0 || f.seconds > 1e6) throw bad("seconds");
      file.seconds = f.seconds;
    }
    return file;
  });
  if (!files.length) throw bad("no files");

  let together = 0;
  const notes = (r.notes === undefined ? [] : array(r.notes, "notes", limits.notes)).map((v): Note => {
    const n = object(v, "note", ["path", "text", "cut"]);
    if (n.cut !== undefined && typeof n.cut !== "boolean") throw bad("cut");
    const note = { path: string(n.path, "note path", limits.name), text: string(n.text, "note text", limits.note), cut: n.cut === true };
    together += bytes(note.text);
    return note;
  });
  if (together > limits.allNotes) throw large("notes together");

  const asking = (r.asking === undefined ? [] : array(r.asking, "asking", topics.length)).map((t) => {
    const topic = topics.find((known) => known === t);
    if (!topic) throw bad("asking");
    return topic;
  });

  return {
    folders: names(r.folders, "folders", limits.folders), nearby: names(r.nearby, "nearby", limits.nearby),
    sharedTags: tags(r.sharedTags, "sharedTags"), files, notes, asking,
  };
}
