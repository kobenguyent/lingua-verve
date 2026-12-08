-- LinguaVerve D1 Sync Schema (Zero-Login Device-Token Auth + Shared/Room Weekly Leagues)

CREATE TABLE IF NOT EXISTS learners (
  learner_id TEXT PRIMARY KEY,
  write_token_hash TEXT NOT NULL,
  display_name TEXT NOT NULL,
  avatar_id TEXT NOT NULL DEFAULT 'owl',
  cefr_level TEXT NOT NULL DEFAULT 'A1',
  room_code TEXT NOT NULL DEFAULT 'global',
  week_key TEXT NOT NULL,
  weekly_xp INTEGER NOT NULL DEFAULT 0,
  total_xp INTEGER NOT NULL DEFAULT 0,
  current_streak INTEGER NOT NULL DEFAULT 0,
  league_tier TEXT NOT NULL DEFAULT 'bronze',
  completed_lessons_count INTEGER NOT NULL DEFAULT 0,
  updated_at TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_learners_room_week_xp
  ON learners (room_code, week_key, weekly_xp DESC, total_xp DESC);

CREATE TABLE IF NOT EXISTS lesson_attempts (
  attempt_id TEXT PRIMARY KEY,
  learner_id TEXT NOT NULL,
  topic_id TEXT NOT NULL,
  lesson_id TEXT NOT NULL,
  kind TEXT NOT NULL,
  xp_earned INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL,
  FOREIGN KEY (learner_id) REFERENCES learners(learner_id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_lesson_attempts_learner_created
  ON lesson_attempts (learner_id, created_at DESC);

CREATE TABLE IF NOT EXISTS exam_attempts (
  attempt_id TEXT PRIMARY KEY,
  learner_id TEXT NOT NULL,
  language_id TEXT NOT NULL,
  cefr_level TEXT NOT NULL,
  overall_score INTEGER NOT NULL,
  passed INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL,
  FOREIGN KEY (learner_id) REFERENCES learners(learner_id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_exam_attempts_learner_created
  ON exam_attempts (learner_id, created_at DESC);
