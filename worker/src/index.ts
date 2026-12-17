// LinguaVerve Secured Cloudflare Worker + D1 Sync & Live League API
// Zero-login device identity protected by per-device SHA-256 hashed write tokens.

export interface Env {
  DB: D1Database;
}

const VALID_AVATARS = new Set([
  "owl",
  "bridge",
  "crown",
  "fox",
  "compass",
  "feather",
  "flame_phoenix",
  "vault_keymaster",
  "berlin_owl",
  "silver_sentinel",
  "gold_laureate",
  "kyoto_kitsune",
  "sapphire_dragon",
  "diamond_astrolabe"
]);
const VALID_FRAMES = new Set(["classic", "flame", "gold", "diamond"]);
const VALID_LEVELS = new Set(["A1", "A2", "B1", "B2", "C1", "C2"]);
const VALID_TIERS = new Set(["bronze", "silver", "gold", "sapphire", "diamond"]);
const VALID_LESSON_KINDS = new Set([
  "audioCloze",
  "sentenceBuilder",
  "storyEpisode",
  "bonusChest",
  "vocabBlitz",
  "bossQuest",
  "placement"
]);

const MAX_BODY_BYTES = 32 * 1024;
const ROOM_REGEX = /^[a-z0-9_-]{1,24}$/;
const UUID_REGEX = /^[a-zA-Z0-9_-]{8,64}$/;
const WEEK_REGEX = /^\d{4}-W\d{2}$/;

const SECURITY_HEADERS: Record<string, string> = {
  "Content-Type": "application/json; charset=utf-8",
  "X-Content-Type-Options": "nosniff",
  "Cache-Control": "no-store",
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
  "Access-Control-Allow-Headers": "Content-Type, X-LinguaVerve-Token"
};

function jsonResponse(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: SECURITY_HEADERS
  });
}

async function sha256Hex(input: string): Promise<string> {
  const bytes = new TextEncoder().encode(input);
  const digest = await crypto.subtle.digest("SHA-256", bytes);
  return Array.from(new Uint8Array(digest))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

function timingSafeEqualHex(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) {
    diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  }
  return diff === 0;
}

function sanitizeRoomCode(raw: unknown): string {
  if (typeof raw !== "string") return "global";
  const normalized = raw.trim().toLowerCase();
  if (!normalized || !ROOM_REGEX.test(normalized)) return "global";
  return normalized;
}

function sanitizeDisplayName(raw: unknown): string {
  if (typeof raw !== "string") return "Learner";
  const cleaned = raw.replace(/[\u0000-\u001F\u007F]/g, "").trim().slice(0, 32);
  return cleaned.length > 0 ? cleaned : "Learner";
}

function clampInt(raw: unknown, min: number, max: number): number {
  const n = typeof raw === "number" && Number.isFinite(raw) ? Math.trunc(raw) : min;
  return Math.max(min, Math.min(max, n));
}

function currentISOWeekKey(now = new Date()): string {
  const d = new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate()));
  const dayNum = d.getUTCDay() || 7;
  d.setUTCDate(d.getUTCDate() + 4 - dayNum);
  const yearStart = new Date(Date.UTC(d.getUTCFullYear(), 0, 1));
  const weekNo = Math.ceil(((d.getTime() - yearStart.getTime()) / 86_400_000 + 1) / 7);
  return `${d.getUTCFullYear()}-W${String(weekNo).padStart(2, "0")}`;
}

interface SyncLessonAttempt {
  attemptId: string;
  topicId: string;
  lessonId: string;
  kind: string;
  xpEarned: number;
  createdAt?: string;
}

interface SyncExamAttempt {
  attemptId: string;
  languageId: string;
  cefrLevel: string;
  overallScore: number;
  passed: boolean;
  createdAt?: string;
}

interface SyncPayload {
  learnerId: string;
  writeToken?: string;
  displayName: string;
  avatarId: string;
  avatarFrameId?: string;
  cefrLevel: string;
  roomCode?: string;
  weekKey?: string;
  weeklyXP: number;
  totalXP: number;
  currentStreak: number;
  leagueTier: string;
  completedLessonsCount?: number;
  lessonAttempts?: SyncLessonAttempt[];
  examAttempts?: SyncExamAttempt[];
}

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    if (request.method === "OPTIONS") {
      return new Response(null, { status: 204, headers: SECURITY_HEADERS });
    }

    const url = new URL(request.url);
    const path = url.pathname;

    try {
      if (request.method === "GET" && (path === "/api/health" || path === "/")) {
        const probe = await env.DB.prepare("SELECT 1 AS ok").first<{ ok: number }>();
        return jsonResponse({
          status: "ok",
          service: "lingua-verve-sync",
          db: probe?.ok === 1 ? "connected" : "degraded",
          weekKey: currentISOWeekKey()
        });
      }

      if (request.method === "GET" && path === "/api/league") {
        return await handleGetLeague(url, env);
      }

      if (request.method === "POST" && path === "/api/sync") {
        return await handlePostSync(request, env);
      }

      return jsonResponse({ error: "Not found" }, 404);
    } catch (err) {
      console.error(JSON.stringify({ event: "worker_error", path, message: String(err) }));
      return jsonResponse({ error: "Internal server error" }, 500);
    }
  }
};

function resolveTierForTotalXP(totalXP: number): string {
  if (totalXP >= 35000) return "diamond";
  if (totalXP >= 15000) return "sapphire";
  if (totalXP >= 5000) return "gold";
  if (totalXP >= 1500) return "silver";
  return "bronze";
}

async function handleGetLeague(url: URL, env: Env): Promise<Response> {
  const roomCode = sanitizeRoomCode(url.searchParams.get("room"));
  const rawWeek = url.searchParams.get("week") ?? "";
  const weekKey = WEEK_REGEX.test(rawWeek) ? rawWeek : currentISOWeekKey();
  const limit = clampInt(Number(url.searchParams.get("limit") ?? 50), 1, 100);

  // Rank all real learners in the room by cumulative Lifetime Total XP (no weekly reset)
  const { results } = await env.DB.prepare(
    `SELECT
       learner_id AS learnerId,
       display_name AS displayName,
       avatar_id AS avatarId,
       avatar_frame_id AS avatarFrameId,
       cefr_level AS cefrLevel,
       room_code AS roomCode,
       week_key AS weekKey,
       total_xp AS weeklyXP,
       total_xp AS totalXP,
       current_streak AS currentStreak,
       league_tier AS leagueTier,
       completed_lessons_count AS completedLessonsCount,
       updated_at AS updatedAt
     FROM learners
     WHERE room_code = ?
     ORDER BY
       total_xp DESC,
       current_streak DESC,
       updated_at ASC
     LIMIT ?`
  )
    .bind(roomCode, limit)
    .all();

  return jsonResponse({
    roomCode,
    weekKey,
    count: results.length,
    standings: results
  });
}

async function handlePostSync(request: Request, env: Env): Promise<Response> {
  const contentLength = Number(request.headers.get("content-length") ?? "0");
  if (contentLength > MAX_BODY_BYTES) {
    return jsonResponse({ error: "Payload too large" }, 413);
  }

  const rawText = await request.text();
  if (rawText.length > MAX_BODY_BYTES) {
    return jsonResponse({ error: "Payload too large" }, 413);
  }

  let body: SyncPayload;
  try {
    body = JSON.parse(rawText) as SyncPayload;
  } catch {
    return jsonResponse({ error: "Invalid JSON payload" }, 400);
  }

  const learnerId = typeof body.learnerId === "string" ? body.learnerId.trim() : "";
  const writeToken = (request.headers.get("X-LinguaVerve-Token") ?? body.writeToken ?? "").trim();

  if (!UUID_REGEX.test(learnerId)) {
    return jsonResponse({ error: "Invalid learnerId format" }, 400);
  }
  if (writeToken.length < 16 || writeToken.length > 128) {
    return jsonResponse({ error: "Missing or invalid write token" }, 401);
  }

  const tokenHash = await sha256Hex(writeToken);

  // Verify ownership if learnerId already exists (prevents anyone from overwriting another player's XP)
  const existing = await env.DB.prepare(
    "SELECT write_token_hash FROM learners WHERE learner_id = ?"
  )
    .bind(learnerId)
    .first<{ write_token_hash: string }>();

  if (existing && !timingSafeEqualHex(existing.write_token_hash, tokenHash)) {
    console.warn(JSON.stringify({ event: "sync_auth_rejected", learnerId }));
    return jsonResponse({ error: "Unauthorized write token for this learner" }, 403);
  }

  const displayName = sanitizeDisplayName(body.displayName);
  const avatarId = VALID_AVATARS.has(body.avatarId) ? body.avatarId : "owl";
  const avatarFrameId = typeof body.avatarFrameId === "string" && VALID_FRAMES.has(body.avatarFrameId)
    ? body.avatarFrameId
    : "classic";
  const cefrLevel = VALID_LEVELS.has(body.cefrLevel) ? body.cefrLevel : "A1";
  const roomCode = sanitizeRoomCode(body.roomCode);
  const weekKey = typeof body.weekKey === "string" && WEEK_REGEX.test(body.weekKey)
    ? body.weekKey
    : currentISOWeekKey();
  const weeklyXP = clampInt(body.weeklyXP, 0, 1_000_000);
  const totalXP = Math.max(weeklyXP, clampInt(body.totalXP, 0, 10_000_000));
  // Enforce authoritative tier server-side from cumulative totalXP
  const leagueTier = resolveTierForTotalXP(totalXP);
  const currentStreak = clampInt(body.currentStreak, 0, 3650);
  const completedLessonsCount = clampInt(body.completedLessonsCount ?? 0, 0, 10_000);
  const nowISO = new Date().toISOString();

  const statements: D1PreparedStatement[] = [
    env.DB.prepare(
      `INSERT INTO learners (
         learner_id, write_token_hash, display_name, avatar_id, avatar_frame_id, cefr_level,
         room_code, week_key, weekly_xp, total_xp, current_streak,
         league_tier, completed_lessons_count, updated_at
       ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
       ON CONFLICT(learner_id) DO UPDATE SET
         display_name = excluded.display_name,
         avatar_id = excluded.avatar_id,
         avatar_frame_id = excluded.avatar_frame_id,
         cefr_level = excluded.cefr_level,
         room_code = excluded.room_code,
         week_key = excluded.week_key,
         weekly_xp = excluded.weekly_xp,
         total_xp = excluded.total_xp,
         current_streak = excluded.current_streak,
         league_tier = excluded.league_tier,
         completed_lessons_count = excluded.completed_lessons_count,
         updated_at = excluded.updated_at`
    ).bind(
      learnerId,
      tokenHash,
      displayName,
      avatarId,
      avatarFrameId,
      cefrLevel,
      roomCode,
      weekKey,
      weeklyXP,
      totalXP,
      currentStreak,
      leagueTier,
      completedLessonsCount,
      nowISO
    )
  ];

  // Idempotently insert up to 25 lesson attempts per sync
  const lessonAttempts = Array.isArray(body.lessonAttempts) ? body.lessonAttempts.slice(0, 25) : [];
  for (const a of lessonAttempts) {
    if (!a || typeof a.attemptId !== "string" || !UUID_REGEX.test(a.attemptId)) continue;
    const topicId = typeof a.topicId === "string" ? a.topicId.slice(0, 64) : "";
    const lessonId = typeof a.lessonId === "string" ? a.lessonId.slice(0, 64) : "";
    const kind = VALID_LESSON_KINDS.has(a.kind) ? a.kind : "audioCloze";
    const xpEarned = clampInt(a.xpEarned, 0, 500);
    const createdAt = typeof a.createdAt === "string" ? a.createdAt.slice(0, 40) : nowISO;
    statements.push(
      env.DB.prepare(
        `INSERT OR IGNORE INTO lesson_attempts
           (attempt_id, learner_id, topic_id, lesson_id, kind, xp_earned, created_at)
         VALUES (?, ?, ?, ?, ?, ?, ?)`
      ).bind(a.attemptId, learnerId, topicId, lessonId, kind, xpEarned, createdAt)
    );
  }

  // Idempotently insert up to 10 exam attempts per sync
  const examAttempts = Array.isArray(body.examAttempts) ? body.examAttempts.slice(0, 10) : [];
  for (const e of examAttempts) {
    if (!e || typeof e.attemptId !== "string" || !UUID_REGEX.test(e.attemptId)) continue;
    const langId = typeof e.languageId === "string" ? e.languageId.slice(0, 32) : "german";
    const level = VALID_LEVELS.has(e.cefrLevel) ? e.cefrLevel : "A1";
    const score = clampInt(e.overallScore, 0, 100);
    const passed = e.passed ? 1 : 0;
    const createdAt = typeof e.createdAt === "string" ? e.createdAt.slice(0, 40) : nowISO;
    statements.push(
      env.DB.prepare(
        `INSERT OR IGNORE INTO exam_attempts
           (attempt_id, learner_id, language_id, cefr_level, overall_score, passed, created_at)
         VALUES (?, ?, ?, ?, ?, ?, ?)`
      ).bind(e.attemptId, learnerId, langId, level, score, passed, createdAt)
    );
  }

  await env.DB.batch(statements);

  console.log(
    JSON.stringify({
      event: "learner_synced",
      learnerId,
      roomCode,
      weekKey,
      weeklyXP,
      lessonAttempts: lessonAttempts.length,
      examAttempts: examAttempts.length
    })
  );

  return jsonResponse({
    ok: true,
    learnerId,
    roomCode,
    weekKey,
    syncedAt: nowISO
  });
}
