-- Issue #9: Add prestige avatar frame column to learners table
ALTER TABLE learners ADD COLUMN avatar_frame_id TEXT NOT NULL DEFAULT 'classic';
