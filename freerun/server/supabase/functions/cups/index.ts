// PROFECT FREERUNN — CUP SYSTEM (servidor). Función Edge de Supabase "cups".
// El juego nunca escribe en la base de datos: todo pasa por aquí. Esta función:
//   · registra el dispositivo (id + secreto; se guarda solo el hash del secreto)
//   · empareja jugadores del mismo modo y dificultad con copas parecidas (la ventana se abre
//     con la espera)
//   · recibe el resultado que informa CADA jugador, lo valida (puntuaciones y tiempos
//     posibles), lo contrasta con lo que vio el rival y solo entonces calcula y aplica las copas
//   · resuelve desconexiones (quien se queda gana si la partida iba avanzada) y abandonos
//     (derrota)
// Las fórmulas son las mismas que scripts/competitive/cups.gd y comp_data.gd.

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

const MODES = ["flip", "race", "freestyle"];
const TIERS = [
  { win: 18, loss: 12 },
  { win: 28, loss: 24 },
  { win: 42, loss: 38 },
];
// Longitud de cada circuito (m) para el tiempo mínimo posible (igual que CompData.path_length)
const CIRCUIT_LEN = [204.1, 221.0, 240.1];
const SEASON_DAYS = 28;
const SEASON_EPOCH = 1767571200;
const START_DELAY_MS = 7000; // tiempo para la presentación VS antes de la cuenta atrás
const REPORT_WAIT_MS = 25000; // espera al informe del rival antes de darlo por desconectado
const CLOCK_SLACK_S = 3; // margen entre el reloj del servidor y el del juego
const STALE_MS = 15 * 60000; // partida sin ningún informe: se anula pasado este tiempo
const MAX_BODY = 16384;

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), { status, headers: { ...CORS, "Content-Type": "application/json" } });
}

// El detalle del error se queda en el registro del servidor, no se enseña fuera
function fail(e: unknown) {
  console.error(e);
  return json({ error: "error del servidor" }, 500);
}

async function sha256(s: string): Promise<string> {
  const d = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(s));
  return [...new Uint8Array(d)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

function seasonAt(unix: number): number {
  return Math.floor((unix - SEASON_EPOCH) / (SEASON_DAYS * 86400)) + 1;
}

function seasonReset(c: number): number {
  return c <= 500 ? c : 500 + Math.floor((c - 500) / 2);
}

function deltaFor(result: string, tier: number, my: number, opp: number): number {
  const t = TIERS[Math.max(0, Math.min(2, tier))];
  const diff = Math.max(-0.6, Math.min(0.6, (opp - my) / 400));
  if (result === "win") return Math.max(Math.round(t.win * (1 + diff)), 5);
  if (result === "loss") {
    let l = Math.max(Math.round(t.loss * (1 - diff)), 3);
    if (my < 100) l = Math.ceil(l * 0.5);
    return -l;
  }
  return Math.round(t.win * diff * 0.5);
}

function cleanName(s: unknown): string {
  const n = String(s ?? "").replace(/[^\p{L}\p{N}_.\- ]/gu, "").trim().slice(0, 16);
  return n.length >= 3 ? n : "Atleta" + Math.floor(Math.random() * 10000).toString().padStart(4, "0");
}

// Puntuación posible para el modo (mismos límites que Cups.validate)
function plausible(mode: string, tier: number, score: number, duration: number): string {
  if (!Number.isFinite(score) || !Number.isFinite(duration)) return "datos no numéricos";
  if (mode === "flip") {
    if (score < -10 || score > 60) return "nota imposible";
    if (duration < 6) return "partida demasiado corta";
  } else if (mode === "race") {
    const minT = (CIRCUIT_LEN[tier] || 200) / 12;
    if (score > 0 && score < minT) return "tiempo imposible";
  } else if (mode === "freestyle") {
    if (score < -2000 || score > 60000) return "puntuación imposible";
    if (duration < 58) return "batalla incompleta";
  } else return "modo desconocido";
  return "";
}

// Nadie puede jugar más deprisa que el reloj del SERVIDOR: la duración (y el tiempo de carrera) que
// dice el jugador tiene que caber entre el inicio de la partida y la llegada de su informe.
function clockError(m: any, rep: any): string {
  const real = (Date.parse(rep.at) - Date.parse(m.start_at)) / 1000;
  const said = Math.max(Number(rep.duration), m.mode === "race" ? Number(rep.my) : 0);
  if (!Number.isFinite(real) || !Number.isFinite(said)) return "datos no numéricos";
  return said > real + CLOCK_SLACK_S ? "más rápido que el reloj" : "";
}

async function auth(body: any) {
  const device = String(body.device_id ?? "");
  const secret = String(body.secret ?? "");
  if (device.length < 16 || secret.length < 24) return null;
  const { data } = await db.from("profiles").select("*").eq("device_id", device).maybeSingle();
  if (!data) return null;
  if (data.secret_hash !== (await sha256(secret + device))) return null;
  return data;
}

async function touch(p: any) {
  // temporada nueva: reinicio suave
  const s = seasonAt(Date.now() / 1000);
  const upd: any = { last_seen: new Date().toISOString() };
  if (p.season !== s) {
    if (p.season > 0) {
      upd.cups = seasonReset(p.cups);
      upd.season_best = upd.cups;
      upd.streak = 0;
    }
    upd.season = s;
  }
  const { data } = await db.from("profiles").update(upd).eq("id", p.id).select("*").single();
  return data ?? p;
}

function publicProfile(p: any) {
  return {
    name: p.name, cups: p.cups, best_cups: p.best_cups, season: p.season, season_best: p.season_best,
    wins: p.wins, losses: p.losses, draws: p.draws, streak: p.streak, title: p.title,
  };
}

async function matchView(m: any, me: string) {
  const oppId = m.a === me ? m.b : m.a;
  let opp: any = null;
  if (oppId) {
    const { data } = await db.from("profiles").select("name,cups,title").eq("id", oppId).single();
    opp = data;
  }
  return {
    id: m.id, mode: m.mode, tier: m.tier, seed: m.seed, start_at: Date.parse(m.start_at),
    side: m.a === me ? 0 : 1, opponent: opp, status: m.status, result: m.result,
  };
}

// ---------------------------------------------------------------- acciones

async function register(body: any) {
  const device = String(body.device_id ?? "");
  const secret = String(body.secret ?? "");
  if (device.length < 16 || secret.length < 24) return json({ error: "credenciales no válidas" }, 400);
  const existing = await auth(body);
  if (existing) {
    const p = await touch(existing);
    return json({ profile: publicProfile(p), now: Date.now() });
  }
  const { data: taken } = await db.from("profiles").select("id").eq("device_id", device).maybeSingle();
  if (taken) return json({ error: "dispositivo ya registrado con otro secreto" }, 403);
  const { data, error } = await db.from("profiles").insert({
    device_id: device, secret_hash: await sha256(secret + device), name: cleanName(body.name),
    season: seasonAt(Date.now() / 1000),
  }).select("*").single();
  if (error) return fail(error);
  return json({ profile: publicProfile(data), now: Date.now() });
}

async function rename(p: any, body: any) {
  const { data } = await db.from("profiles").update({ name: cleanName(body.name), title: String(body.title ?? "").replace(/[\u0000-\u001f<>]/g, "").slice(0, 32) })
    .eq("id", p.id).select("*").single();
  return json({ profile: publicProfile(data), now: Date.now() });
}

async function matchedReply(p: any, matchId: string) {
  const { data: m } = await db.from("matches").select("*").eq("id", matchId).single();
  await db.from("tickets").delete().eq("profile_id", p.id);
  return json({ status: "matched", match: await matchView(m, p.id), now: Date.now() });
}

// ¿Me ha emparejado otro jugador entre medias? (mi ticket tiene partida)
async function claimedMe(p: any): Promise<string> {
  const { data: t } = await db.from("tickets").select("match_id").eq("profile_id", p.id).maybeSingle();
  return t?.match_id ?? "";
}

async function queue(p: any, body: any) {
  const mode = String(body.mode);
  const tier = Number(body.tier);
  if (!MODES.includes(mode) || ![0, 1, 2].includes(tier)) return json({ error: "modo no válido" }, 400);
  const now = new Date();
  let { data: mine } = await db.from("tickets").select("*").eq("profile_id", p.id).maybeSingle();
  if (mine?.match_id) return await matchedReply(p, mine.match_id);
  if (mine && (mine.mode !== mode || mine.tier !== tier)) {
    await db.from("tickets").delete().eq("profile_id", p.id).is("match_id", null);
    mine = null;
  }
  const created = mine ? Date.parse(mine.created_at) : now.getTime();
  const createdIso = new Date(created).toISOString();
  const waited = (now.getTime() - created) / 1000;
  // ventana de copas: ±60 y se abre 20 por segundo de espera (máx ±400)
  const win = Math.min(60 + waited * 20, 400);
  const fresh = new Date(now.getTime() - 8000).toISOString();
  // Solo se empareja con tickets MÁS ANTIGUOS que el propio: dos jugadores nunca se reservan
  // el uno al otro a la vez
  const { data: cands } = await db.from("tickets").select("*")
    .eq("mode", mode).eq("tier", tier).is("match_id", null).neq("profile_id", p.id)
    .gte("updated_at", fresh).lte("created_at", createdIso).gte("cups", p.cups - win).lte("cups", p.cups + win)
    .order("created_at", { ascending: true }).limit(5);
  for (const c of cands ?? []) {
    if (Date.parse(c.created_at) === created && c.profile_id > p.id) continue;
    if (mine) {
      // me retiro de la cola antes de reservar (si alguien me reservó ya, voy con él)
      const { data: gone } = await db.from("tickets").delete().eq("profile_id", p.id).is("match_id", null).select("profile_id");
      if (!gone || gone.length === 0) {
        const mid = await claimedMe(p);
        if (mid) return await matchedReply(p, mid);
      }
      mine = null;
    }
    const { data: m, error } = await db.from("matches").insert({
      mode, tier, seed: Math.floor(Math.random() * 2147483647), a: c.profile_id, b: p.id,
      a_cups: c.cups, b_cups: p.cups, start_at: new Date(now.getTime() + START_DELAY_MS).toISOString(),
    }).select("*").single();
    if (error || !m) continue;
    const { data: claimed } = await db.from("tickets").update({ match_id: m.id })
      .eq("profile_id", c.profile_id).is("match_id", null).select("profile_id");
    if (claimed && claimed.length > 0) {
      return json({ status: "matched", match: await matchView(m, p.id), now: Date.now() });
    }
    await db.from("matches").delete().eq("id", m.id);
  }
  // sigo en la cola (sin pisar una reserva que me hayan hecho entre medias)
  if (mine) {
    const { data: upd } = await db.from("tickets").update({ cups: p.cups, updated_at: now.toISOString() })
      .eq("profile_id", p.id).is("match_id", null).select("profile_id");
    if (!upd || upd.length === 0) {
      const mid = await claimedMe(p);
      if (mid) return await matchedReply(p, mid);
    }
  } else {
    await db.from("tickets").upsert({ profile_id: p.id, mode, tier, cups: p.cups, updated_at: now.toISOString(),
      created_at: createdIso, match_id: null }, { onConflict: "profile_id", ignoreDuplicates: true });
    const mid = await claimedMe(p);
    if (mid) return await matchedReply(p, mid);
  }
  return json({ status: "waiting", waited, window: Math.round(win), now: Date.now() });
}

async function cancel(p: any) {
  // si justo te acaban de emparejar, se devuelve la partida (no se pierde al rival)
  const { data: mine } = await db.from("tickets").select("*").eq("profile_id", p.id).maybeSingle();
  if (mine?.match_id) {
    const { data: m } = await db.from("matches").select("*").eq("id", mine.match_id).single();
    await db.from("tickets").delete().eq("profile_id", p.id);
    if (m) return json({ status: "matched", match: await matchView(m, p.id), now: Date.now() });
  }
  const { data: gone } = await db.from("tickets").delete().eq("profile_id", p.id).is("match_id", null).select("profile_id");
  if (!gone || gone.length === 0) {
    // otro jugador te emparejó justo ahora: no se pierde la partida
    const { data: t2 } = await db.from("tickets").select("*").eq("profile_id", p.id).maybeSingle();
    if (t2?.match_id) {
      const { data: m } = await db.from("matches").select("*").eq("id", t2.match_id).single();
      await db.from("tickets").delete().eq("profile_id", p.id);
      if (m) return json({ status: "matched", match: await matchView(m, p.id), now: Date.now() });
    }
  }
  return json({ status: "cancelled", now: Date.now() });
}

// Partida contra un rival del juego (sin rival online disponible): se registra igual en el
// servidor para que las copas sean las de tu perfil, con la misma validación.
async function botMatch(p: any, body: any) {
  const mode = String(body.mode);
  const tier = Number(body.tier);
  if (!MODES.includes(mode) || ![0, 1, 2].includes(tier)) return json({ error: "modo no válido" }, 400);
  // una sola partida abierta a la vez: no se pueden acumular para cobrarlas todas juntas
  await db.from("matches").update({ status: "void", result: { status: "void", reason: "se empezó otra partida" } })
    .eq("a", p.id).is("b", null).eq("status", "ready");
  const oppCups = Math.max(0, Math.min(p.cups + 90, Math.max(p.cups - 90, Number(body.opp_cups) || p.cups)));
  const { data: m, error } = await db.from("matches").insert({
    mode, tier, seed: Math.floor(Math.random() * 2147483647), a: p.id, b: null, a_cups: p.cups, b_cups: oppCups,
    start_at: new Date().toISOString(),
  }).select("*").single();
  if (error) return fail(error);
  return json({ match: await matchView(m, p.id), opp_cups: oppCups, now: Date.now() });
}

// ¿Coinciden lo que dice cada jugador de sí mismo con lo que vio el otro?
function agrees(mode: string, own: number, seen: number): boolean {
  if (!Number.isFinite(seen)) return true;
  if (mode === "flip") return Math.abs(own - seen) <= 0.25;
  if (mode === "race") return Math.abs(own - seen) <= 0.35 || (own <= 0 && seen <= 0);
  return Math.abs(own - seen) <= Math.max(10, Math.abs(own) * 0.02);
}

function better(mode: string, a: number, b: number): number {
  // 1 si gana a, -1 si gana b, 0 empate
  if (mode === "race") {
    if (a > 0 && (b <= 0 || a < b - 0.005)) return 1;
    if (b > 0 && (a <= 0 || b < a - 0.005)) return -1;
    return 0;
  }
  const eps = mode === "flip" ? 0.05 : 0.5;
  return a > b + eps ? 1 : b > a + eps ? -1 : 0;
}

async function applyCups(id: string, result: string, tier: number, opp: number, abandon = false) {
  const { data: p } = await db.from("profiles").select("*").eq("id", id).single();
  if (!p) return null;
  let d = deltaFor(result, tier, p.cups, opp);
  if (result === "win" && p.streak >= 2) d += Math.min(p.streak, 5);
  if (abandon) d += Math.round(d * 0.25);
  const cups = Math.max(0, p.cups + d);
  const upd: any = {
    cups, best_cups: Math.max(p.best_cups, cups), season_best: Math.max(p.season_best, cups),
    wins: p.wins + (result === "win" ? 1 : 0), losses: p.losses + (result === "loss" ? 1 : 0),
    draws: p.draws + (result === "draw" ? 1 : 0),
    streak: result === "win" ? Math.max(p.streak, 0) + 1 : result === "loss" ? Math.min(p.streak, 0) - 1 : p.streak,
  };
  await db.from("profiles").update(upd).eq("id", id);
  return { before: p.cups, after: cups, delta: cups - p.cups };
}

// Decide el resultado SIN tocar las copas (plan). Devuelve null si aún hay que esperar.
// outcomes: [id, resultado, copas del rival, abandono]
function resolve(m: any): any {
  const reps = m.reports ?? {};
  const ra = reps[m.a];
  const rb = m.b ? reps[m.b] : null;
  if (!m.b) {
    // contra rival del juego: solo el informe del jugador
    if (!ra) return null;
    const err = ra.abandon ? "" : plausible(m.mode, m.tier, ra.my, ra.duration) || clockError(m, ra);
    if (err) return { status: "void", reason: err };
    const r = ra.abandon ? "loss" : ra.result;
    if (!["win", "loss", "draw"].includes(r)) return { status: "void", reason: "resultado desconocido" };
    if (r === "win" && m.mode === "race" && !(ra.my > 0)) return { status: "void", reason: "ganó sin llegar a la meta" };
    return { status: "done", outcomes: [[m.a, r, m.b_cups, !!ra.abandon]] };
  }
  const late = Date.now() - Math.max(Date.parse(ra?.at ?? 0) || 0, Date.parse(rb?.at ?? 0) || 0) > REPORT_WAIT_MS;
  if (!ra || !rb) {
    const present = ra ? "a" : rb ? "b" : "";
    if (!present) {
      // preguntar sin haber informado no puede anular la partida del rival
      return Date.now() - Date.parse(m.start_at) > STALE_MS ? { status: "void", reason: "nadie informó" } : null;
    }
    // el plazo lo mide el servidor: el cliente no puede saltárselo
    if (!late) return null;
    const rep = present === "a" ? ra : rb;
    const me = present === "a" ? m.a : m.b;
    const other = present === "a" ? m.b : m.a;
    const meOpp = present === "a" ? m.b_cups : m.a_cups;
    const otherOpp = present === "a" ? m.a_cups : m.b_cups;
    if (rep.abandon) return { status: "done", outcomes: [[me, "loss", meOpp, true], [other, "win", otherOpp, false]] };
    const err = clockError(m, rep);
    if (err) return { status: "void", reason: err };
    // el rival desapareció: gana quien queda solo si la partida iba avanzada
    if ((rep.progress ?? 0) >= 0.5) {
      return { status: "done", reason: "rival desconectado", outcomes: [[me, "win", meOpp, false], [other, "loss", otherOpp, true]] };
    }
    return { status: "void", reason: "desconexión al principio: no cuenta" };
  }
  if (ra.abandon || rb.abandon) {
    if (ra.abandon && rb.abandon) return { status: "void", reason: "los dos abandonaron" };
    const aLost = !!ra.abandon;
    return { status: "done", outcomes: [[m.a, aLost ? "loss" : "win", m.b_cups, aLost], [m.b, aLost ? "win" : "loss", m.a_cups, !aLost]] };
  }
  for (const r of [ra, rb]) {
    const err = plausible(m.mode, m.tier, r.my, r.duration) || clockError(m, r);
    if (err) return { status: "void", reason: err };
  }
  if (!agrees(m.mode, ra.my, rb.opp_seen) || !agrees(m.mode, rb.my, ra.opp_seen)) {
    return { status: "void", reason: "los resultados no coinciden" };
  }
  const w = better(m.mode, ra.my, rb.my);
  const resA = w > 0 ? "win" : w < 0 ? "loss" : "draw";
  const resB = w > 0 ? "loss" : w < 0 ? "win" : "draw";
  return { status: "done", scores: { [m.a]: ra.my, [m.b]: rb.my }, outcomes: [[m.a, resA, m.b_cups, false], [m.b, resB, m.a_cups, false]] };
}

async function report(p: any, body: any) {
  const mid = String(body.match_id);
  let { data: m } = await db.from("matches").select("*").eq("id", mid).maybeSingle();
  if (!m || (m.a !== p.id && m.b !== p.id)) return json({ error: "partida no encontrada" }, 404);
  const answer = async () => {
    const { data: fresh } = await db.from("matches").select("*").eq("id", mid).single();
    const { data: me } = await db.from("profiles").select("*").eq("id", p.id).single();
    return json({ status: fresh.status, result: fresh.result, mine: fresh.result?.results?.[p.id],
      cups: fresh.result?.cups?.[p.id], profile: publicProfile(me), now: Date.now() });
  };
  if (m.status !== "ready") return m.status === "resolving" ? json({ status: "waiting", now: Date.now() }) : await answer();
  if (body.report && !(m.reports ?? {})[p.id]) {
    const r = body.report;
    const rep = {
      result: String(r.result ?? ""), my: Number(r.my ?? 0), opp_seen: r.opp_seen === undefined ? null : Number(r.opp_seen),
      duration: Number(r.duration ?? 0), progress: Number(r.progress ?? 0), abandon: !!r.abandon, at: new Date().toISOString(),
    };
    // escritura atómica (los dos jugadores pueden informar a la vez)
    await db.rpc("merge_report", { mid, pid: p.id, rep });
    ({ data: m } = await db.from("matches").select("*").eq("id", mid).single());
  }
  for (const k of Object.keys(m.reports ?? {})) {
    const v = m.reports[k];
    if (v && v.opp_seen === null) v.opp_seen = NaN;
  }
  const plan = resolve(m);
  if (!plan) return json({ status: "waiting", now: Date.now() });
  // solo UNA petición resuelve la partida (la que la reserva); así las copas se aplican una vez
  const { data: claimed } = await db.from("matches").update({ status: "resolving" }).eq("id", mid).eq("status", "ready").select("id");
  if (!claimed || claimed.length === 0) return await answer();
  const res: any = { status: plan.status, reason: plan.reason, scores: plan.scores };
  if (plan.status === "done") {
    res.cups = {};
    res.results = {};
    for (const [id, r, opp, ab] of plan.outcomes) {
      res.cups[id] = await applyCups(id, r, m.tier, opp, ab);
      res.results[id] = r;
    }
  }
  await db.from("matches").update({ status: plan.status, result: res }).eq("id", mid);
  return await answer();
}

async function leaderboard() {
  const { data } = await db.from("profiles").select("name,cups,title").order("cups", { ascending: false }).limit(20);
  return json({ top: data ?? [], now: Date.now() });
}

// Informe de una recarga del navegador (la pestaña se cerró sola): datos técnicos del juego
// (minutos, memoria, FPS, zona, versión, navegador). Se guardan los 200 últimos por dispositivo.
async function diag(p: any, body: any) {
  const raw = JSON.stringify(body.data ?? {}).slice(0, 4000);
  await db.from("diag_reports").insert({ profile_id: p.id, data: JSON.parse(raw.length < 4000 ? raw : "{}") });
  const { data: old } = await db.from("diag_reports").select("id").eq("profile_id", p.id)
    .order("created_at", { ascending: false }).range(200, 400);
  if (old && old.length) await db.from("diag_reports").delete().in("id", old.map((r: any) => r.id));
  return json({ ok: true });
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: CORS });
  if (req.method !== "POST") return json({ error: "solo POST" }, 405);
  let body: any;
  try {
    const raw = await req.text();
    if (raw.length > MAX_BODY) return json({ error: "petición demasiado grande" }, 413);
    body = JSON.parse(raw);
    if (!body || typeof body !== "object") throw new Error("vacío");
  } catch {
    return json({ error: "JSON no válido" }, 400);
  }
  const action = String(body.action ?? "");
  try {
    if (action === "register") return await register(body);
    if (action === "leaderboard") return await leaderboard();
    const p = await auth(body);
    if (!p) return json({ error: "no autorizado" }, 401);
    switch (action) {
      case "profile": return json({ profile: publicProfile(await touch(p)), now: Date.now() });
      case "rename": return await rename(p, body);
      case "queue": return await queue(p, body);
      case "cancel": return await cancel(p);
      case "bot_match": return await botMatch(p, body);
      case "report": return await report(p, body);
      case "diag": return await diag(p, body);
    }
    return json({ error: "acción desconocida" }, 400);
  } catch (e) {
    return fail(e);
  }
});
