// PROJECT FREERUN — FREERUN CREATOR (servidor). Función Edge de Supabase "creator".
// Publicación y comunidad de mapas creados por los jugadores:
//   publish · mine · unpublish · list · get · play · rate · score · scores
// Usa la misma identidad de dispositivo que "cups" (tabla profiles: id + hash del secreto).
// El mapa se vuelve a validar aquí (estructura, límites, salida y meta) y el juego lo valida otra
// vez contra su catálogo al descargarlo: un mapa manipulado no llega a jugarse.

import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2.45.4";

const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
  auth: { persistSession: false },
});

const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

// Mismos límites que scripts/creator/creator_map.gd
const LIM = {
  objects: 800, lights: 24, dynamic: 60, checkpoints: 30, half: 150, minY: -10, maxY: 80,
  name: 40, desc: 280, tags: 6, json: 220_000, cover: 80_000, maxMapsPerAuthor: 40,
};
const LIGHT_TYPES = new Set(["lamp"]);
const DYN_TYPES = new Set(["mover", "lift", "spinner", "pendulum", "swinger", "vanish", "roller", "booster", "launcher", "fan", "conveyor",
  "door_auto", "spikes", "flame", "crusher", "crumble", "switch", "sensor", "timer", "combiner", "gem"]);
const PAGE = 24;

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), { status, headers: { ...CORS, "Content-Type": "application/json" } });
}

async function sha256(s: string): Promise<string> {
  const d = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(s));
  return [...new Uint8Array(d)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

async function auth(body: any) {
  const device = String(body.device_id ?? "");
  const secret = String(body.secret ?? "");
  if (device.length < 16 || secret.length < 24) return null;
  const { data } = await db.from("profiles").select("id,name,secret_hash").eq("device_id", device).maybeSingle();
  if (!data) return null;
  if (data.secret_hash !== (await sha256(secret + device))) return null;
  return data;
}

function weekNow(): number {
  return Math.floor(Date.now() / 1000 / (7 * 86400));
}

function clean(s: unknown, max: number): string {
  return String(s ?? "").replace(/[\u0000-\u001f<>]/g, "").trim().slice(0, max);
}

function num(v: unknown): boolean {
  return typeof v === "number" && Number.isFinite(v);
}

function vec3(v: unknown, lo: number, hi: number): boolean {
  return Array.isArray(v) && v.length === 3 && v.every((x) => num(x) && (x as number) >= lo && (x as number) <= hi);
}

// Validación estructural del mapa. Devuelve el primer error o "".
function validate(m: any): string {
  if (!m || typeof m !== "object") return "mapa vacío";
  if (m.v !== 1) return "versión de mapa no admitida";
  const objs = m.objs;
  if (!Array.isArray(objs) || objs.length < 2) return "el mapa no tiene piezas";
  if (objs.length > LIM.objects) return `más de ${LIM.objects} piezas`;
  const ids = new Set<number>();
  let starts = 0, finishes = 0, lights = 0, dyn = 0, cps = 0;
  for (const o of objs) {
    if (!o || typeof o !== "object") return "pieza no válida";
    if (!Number.isInteger(o.i) || ids.has(o.i)) return "ids de pieza repetidos";
    ids.add(o.i);
    if (typeof o.t !== "string" || !/^[a-z_]{2,24}$/.test(o.t)) return "tipo de pieza no válido";
    if (!vec3(o.p, -LIM.half - 5, LIM.half + 5) || o.p[1] < LIM.minY || o.p[1] > LIM.maxY) return "pieza fuera del área";
    if (!vec3(o.r, -360, 360)) return "giro no válido";
    if (!vec3(o.s, 0.02, 80)) return "tamaño no válido";
    if (typeof o.m !== "string" || o.m.length > 24) return "material no válido";
    if (o.c && JSON.stringify(o.c).length > 200) return "ajustes demasiado grandes";
    if (o.t === "start") starts++;
    if (o.t === "finish") finishes++;
    if (o.t === "checkpoint") cps++;
    if (LIGHT_TYPES.has(o.t)) lights++;
    if (DYN_TYPES.has(o.t)) dyn++;
  }
  if (starts !== 1) return "el mapa necesita una salida";
  if (finishes !== 1) return "el mapa necesita una meta";
  if (lights > LIM.lights) return "demasiadas luces";
  if (dyn > LIM.dynamic) return "demasiados mecanismos";
  if (cps > LIM.checkpoints) return "demasiados checkpoints";
  return "";
}

function card(r: any, names: Record<string, string>) {
  return {
    id: r.id, name: r.name, author: names[r.author_id] ?? "?", desc: r.descr, tags: r.tags, diff: r.diff,
    objs: r.objs, plays: r.plays, rating: r.rating_n ? r.rating_sum / r.rating_n : 0, votes: r.rating_n,
    cover: r.cover, allow_copy: r.allow_copy, updated: Date.parse(r.updated_at) / 1000,
  };
}

async function authorNames(ids: string[]): Promise<Record<string, string>> {
  const out: Record<string, string> = {};
  const uniq = [...new Set(ids)];
  if (!uniq.length) return out;
  const { data } = await db.from("profiles").select("id,name").in("id", uniq);
  for (const p of data ?? []) out[p.id] = p.name;
  return out;
}

const CARD_COLS = "id,author_id,name,descr,tags,diff,objs,plays,rating_sum,rating_n,cover,allow_copy,updated_at";

async function publish(p: any, body: any) {
  const raw = typeof body.map === "string" ? body.map : JSON.stringify(body.map ?? null);
  if (raw.length > LIM.json) return json({ error: "el mapa es demasiado grande" }, 400);
  let m: any;
  try { m = JSON.parse(raw); } catch { return json({ error: "mapa no válido" }, 400); }
  const err = validate(m);
  if (err) return json({ error: err }, 400);
  const name = clean(body.name ?? m.name, LIM.name);
  if (name.length < 2) return json({ error: "el mapa necesita un nombre" }, 400);
  const cover = String(body.cover ?? "");
  if (cover.length > LIM.cover || !/^[A-Za-z0-9+/=]*$/.test(cover)) return json({ error: "portada no válida" }, 400);
  const tags = (Array.isArray(body.tags) ? body.tags : []).slice(0, LIM.tags).map((t: unknown) => clean(t, 16)).filter((t: string) => t);
  const localId = clean(m.id, 64);
  const { count } = await db.from("creator_maps").select("id", { count: "exact", head: true }).eq("author_id", p.id);
  const { data: prev } = await db.from("creator_maps").select("id,version").eq("author_id", p.id).eq("local_id", localId).maybeSingle();
  if (!prev && (count ?? 0) >= LIM.maxMapsPerAuthor) return json({ error: `máximo ${LIM.maxMapsPerAuthor} mapas publicados` }, 400);
  const row = {
    author_id: p.id, local_id: localId, name, descr: clean(body.desc, LIM.desc), tags,
    diff: Math.max(1, Math.min(4, Number(body.diff) || 2)), data: m, cover, objs: m.objs.length,
    public: body.public !== false, allow_copy: body.allow_copy === true,
    version: (prev?.version ?? 0) + 1, updated_at: new Date().toISOString(),
  };
  const q = prev
    ? db.from("creator_maps").update(row).eq("id", prev.id).select("id").single()
    : db.from("creator_maps").insert(row).select("id").single();
  const { data, error } = await q;
  if (error) return json({ error: error.message }, 500);
  return json({ ok: true, id: data.id, version: row.version });
}

async function mine(p: any) {
  const { data } = await db.from("creator_maps").select(CARD_COLS + ",local_id,public").eq("author_id", p.id).order("updated_at", { ascending: false });
  return json({ maps: (data ?? []).map((r: any) => ({ ...card(r, { [p.id]: p.name }), local_id: r.local_id, public: r.public })) });
}

async function unpublish(p: any, body: any) {
  await db.from("creator_maps").delete().eq("id", String(body.id ?? "")).eq("author_id", p.id);
  return json({ ok: true });
}

async function list(body: any) {
  const sort = String(body.sort ?? "popular");
  const page = Math.max(0, Math.min(50, Number(body.page) || 0));
  let q = db.from("creator_maps").select(CARD_COLS).eq("public", true);
  const text = clean(body.q, 40);
  if (text) q = q.ilike("name", `%${text.replace(/[%_]/g, "")}%`);
  if (Array.isArray(body.ids)) q = q.in("id", body.ids.slice(0, 60).map(String));
  if (sort === "recent") q = q.order("updated_at", { ascending: false });
  else if (sort === "played") q = q.order("plays", { ascending: false });
  else if (sort === "rated") q = q.order("rating_n", { ascending: false }).order("rating_sum", { ascending: false });
  else q = q.order("plays", { ascending: false }).order("rating_sum", { ascending: false });
  const { data, error } = await q.range(page * PAGE, page * PAGE + PAGE - 1);
  if (error) return json({ error: error.message }, 500);
  let rows = data ?? [];
  if (sort === "rated") rows = rows.sort((a: any, b: any) => (b.rating_n ? b.rating_sum / b.rating_n : 0) - (a.rating_n ? a.rating_sum / a.rating_n : 0));
  const names = await authorNames(rows.map((r: any) => r.author_id));
  return json({ maps: rows.map((r: any) => card(r, names)), page });
}

async function get(p: any, body: any) {
  const { data } = await db.from("creator_maps").select(CARD_COLS + ",data,public").eq("id", String(body.id ?? "")).maybeSingle();
  if (!data || (!data.public && data.author_id !== p.id)) return json({ error: "el mapa ya no existe" }, 404);
  const names = await authorNames([data.author_id]);
  const { data: mine } = await db.from("creator_ratings").select("stars").eq("map_id", data.id).eq("profile_id", p.id).maybeSingle();
  return json({ map: data.data, info: { ...card(data, names), my_stars: mine?.stars ?? 0, own: data.author_id === p.id } });
}

async function play(body: any) {
  const id = String(body.id ?? "");
  const { data } = await db.from("creator_maps").select("plays").eq("id", id).maybeSingle();
  if (data) await db.from("creator_maps").update({ plays: data.plays + 1 }).eq("id", id);
  return json({ ok: true });
}

async function rate(p: any, body: any) {
  const id = String(body.id ?? "");
  const stars = Math.round(Number(body.stars));
  if (!(stars >= 1 && stars <= 5)) return json({ error: "valoración no válida" }, 400);
  const { data: m } = await db.from("creator_maps").select("author_id,rating_sum,rating_n").eq("id", id).maybeSingle();
  if (!m) return json({ error: "el mapa ya no existe" }, 404);
  if (m.author_id === p.id) return json({ error: "no puedes valorar tu propio mapa" }, 400);
  const { data: old } = await db.from("creator_ratings").select("stars").eq("map_id", id).eq("profile_id", p.id).maybeSingle();
  await db.from("creator_ratings").upsert({ map_id: id, profile_id: p.id, stars });
  const sum = m.rating_sum + stars - (old?.stars ?? 0);
  const n = m.rating_n + (old ? 0 : 1);
  await db.from("creator_maps").update({ rating_sum: sum, rating_n: n }).eq("id", id);
  return json({ ok: true, rating: n ? sum / n : 0, votes: n });
}

async function score(p: any, body: any) {
  const id = String(body.id ?? "");
  const ms = Math.round(Number(body.time) * 1000);
  // Tiempo mínimo creíble: 3 s y 0,09 s por metro de distancia en línea recta entre salida y meta
  const { data: m } = await db.from("creator_maps").select("data").eq("id", id).maybeSingle();
  if (!m) return json({ error: "el mapa ya no existe" }, 404);
  const objs: any[] = m.data.objs ?? [];
  const s = objs.find((o) => o.t === "start"), f = objs.find((o) => o.t === "finish");
  const dist = s && f ? Math.hypot(s.p[0] - f.p[0], s.p[2] - f.p[2]) : 0;
  if (!(ms >= Math.max(3000, dist * 90) && ms < 3_600_000)) return json({ error: "tiempo no válido" }, 400);
  const week = weekNow();
  const { data: old } = await db.from("creator_scores").select("time_ms").eq("map_id", id).eq("profile_id", p.id).eq("week", week).maybeSingle();
  if (!old || ms < old.time_ms) {
    await db.from("creator_scores").upsert({ map_id: id, profile_id: p.id, week, time_ms: ms, created_at: new Date().toISOString() });
  }
  return json({ ok: true, best: !old || ms < old.time_ms });
}

async function scores(p: any, body: any) {
  const id = String(body.id ?? "");
  const scope = String(body.scope ?? "global");
  let q = db.from("creator_scores").select("profile_id,time_ms,week").eq("map_id", id);
  if (scope === "week") q = q.eq("week", weekNow());
  if (scope === "mine") q = q.eq("profile_id", p.id);
  const { data } = await q.order("time_ms", { ascending: true }).limit(400);
  if (scope === "mine") {
    // historial: mi mejor tiempo de cada semana, de la más reciente a la más antigua
    const mine = (data ?? []).slice().sort((a: any, b: any) => Number(b.week) - Number(a.week));
    const rows = mine.map((r: any, i: number) => ({ pos: i + 1, name: `Semana del ${new Date(Number(r.week) * 7 * 86400000).toISOString().slice(0, 10).split("-").reverse().join("/")}`, time: r.time_ms / 1000, me: true }));
    const bestMs = Math.min(...mine.map((r: any) => r.time_ms));
    return json({ rows, me: rows.length ? { pos: 0, time: bestMs / 1000 } : null, total: rows.length });
  }
  const best: Record<string, number> = {};
  for (const r of data ?? []) if (!(r.profile_id in best)) best[r.profile_id] = r.time_ms;
  const top = Object.entries(best).sort((a, b) => a[1] - b[1]);
  const names = await authorNames(top.slice(0, 50).map((e) => e[0]));
  const rows = top.slice(0, 50).map(([pid, ms], i) => ({ pos: i + 1, name: names[pid] ?? "?", time: ms / 1000, me: pid === p.id }));
  const myIdx = top.findIndex((e) => e[0] === p.id);
  return json({ rows, me: myIdx >= 0 ? { pos: myIdx + 1, time: top[myIdx][1] / 1000 } : null, total: top.length });
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: CORS });
  if (req.method !== "POST") return json({ error: "solo POST" }, 405);
  let body: any;
  try {
    body = await req.json();
  } catch {
    return json({ error: "JSON no válido" }, 400);
  }
  const action = String(body.action ?? "");
  try {
    if (action === "list") return await list(body);
    const p = await auth(body);
    if (!p) return json({ error: "no autorizado" }, 401);
    switch (action) {
      case "publish": return await publish(p, body);
      case "mine": return await mine(p);
      case "unpublish": return await unpublish(p, body);
      case "get": return await get(p, body);
      case "play": return await play(body);
      case "rate": return await rate(p, body);
      case "score": return await score(p, body);
      case "scores": return await scores(p, body);
    }
    return json({ error: "acción desconocida" }, 400);
  } catch (e) {
    return json({ error: String(e) }, 500);
  }
});
