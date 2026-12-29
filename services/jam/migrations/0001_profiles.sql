CREATE TABLE users (
  id TEXT PRIMARY KEY,
  username TEXT UNIQUE COLLATE NOCASE,
  display_name TEXT,
  avatar_key TEXT,
  avatar_revision INTEGER NOT NULL DEFAULT 0,
  revision INTEGER NOT NULL DEFAULT 1,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL,
  username_changed_at INTEGER,
  deleted_at INTEGER,
  delete_hash TEXT,
  admission_id TEXT UNIQUE,
  provision_hash TEXT UNIQUE
);

CREATE INDEX deleted_profiles ON users(deleted_at) WHERE deleted_at IS NOT NULL;
CREATE INDEX profile_receipts ON users(created_at) WHERE provision_hash IS NOT NULL;

CREATE TABLE passwords (
  user_id TEXT PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
  verifier TEXT NOT NULL,
  changed_at INTEGER NOT NULL
);

CREATE TABLE sessions (
  hash TEXT PRIMARY KEY,
  user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  created_at INTEGER NOT NULL,
  expires_at INTEGER NOT NULL
);
CREATE INDEX session_owner ON sessions(user_id);
CREATE INDEX session_expiry ON sessions(expires_at);

CREATE TABLE profile_rooms (
  user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  room_id TEXT NOT NULL,
  member_id TEXT NOT NULL,
  expires_at INTEGER NOT NULL,
  synced_revision INTEGER NOT NULL DEFAULT 0,
  next_attempt_at INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY(user_id, member_id)
);
CREATE INDEX profile_room_expiry ON profile_rooms(expires_at);

CREATE TABLE avatar_cleanup (
  object_key TEXT PRIMARY KEY,
  due_at INTEGER NOT NULL
);
CREATE INDEX avatar_cleanup_due ON avatar_cleanup(due_at);

CREATE TRIGGER retire_previous_avatar AFTER UPDATE OF avatar_key ON users
WHEN OLD.avatar_key IS NOT NULL AND OLD.avatar_key IS NOT NEW.avatar_key
BEGIN
  INSERT OR REPLACE INTO avatar_cleanup VALUES (OLD.avatar_key, NEW.updated_at);
END;

CREATE TRIGGER purge_authentication AFTER UPDATE OF deleted_at ON users
WHEN OLD.deleted_at IS NULL AND NEW.deleted_at IS NOT NULL
BEGIN
  DELETE FROM sessions WHERE user_id = NEW.id;
  DELETE FROM passwords WHERE user_id = NEW.id;
END;
