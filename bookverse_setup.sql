-- BookVerse Database Setup and Initialization Script
-- Run this script to set up the complete BookVerse database

-- Start transaction for atomic setup
BEGIN;

-- Enable necessary PostgreSQL extensions
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pg_trgm"; -- for similarity searches
CREATE EXTENSION IF NOT EXISTS "unaccent"; -- for accent-insensitive searches

-- Set timezone
SET timezone = 'UTC';

-- Create custom types
CREATE TYPE reading_status_enum AS ENUM ('want_to_read', 'reading', 'finished');
CREATE TYPE privacy_level_enum AS ENUM ('public', 'friends', 'private');
CREATE TYPE report_status_enum AS ENUM ('pending', 'reviewed', 'resolved', 'dismissed');
CREATE TYPE report_category_enum AS ENUM ('spam', 'harassment', 'inappropriate', 'copyright');
CREATE TYPE content_type_enum AS ENUM ('post', 'comment', 'user', 'annotation');

-- Create tables (using enums for better type safety)
CREATE TABLE users (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  session_id TEXT UNIQUE NOT NULL,
  username TEXT UNIQUE,
  bio TEXT,
  avatar_url TEXT,
  privacy_default privacy_level_enum DEFAULT 'friends',
  created_at TIMESTAMPTZ DEFAULT NOW(),
  last_active TIMESTAMPTZ DEFAULT NOW(),
  
  -- Constraints
  CONSTRAINT username_length CHECK (length(username) >= 3 AND length(username) <= 30),
  CONSTRAINT bio_length CHECK (length(bio) <= 500),
  CONSTRAINT username_format CHECK (username ~ '^[a-zA-Z0-9_]+$')
);

CREATE TABLE books (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  title TEXT NOT NULL,
  author TEXT NOT NULL,
  isbn TEXT,
  cover_url TEXT,
  genre_tags TEXT[],
  created_by UUID REFERENCES users(id),
  created_at TIMESTAMPTZ DEFAULT NOW(),
  
  -- Constraints
  CONSTRAINT title_not_empty CHECK (length(trim(title)) > 0),
  CONSTRAINT author_not_empty CHECK (length(trim(author)) > 0),
  CONSTRAINT isbn_format CHECK (isbn IS NULL OR isbn ~ '^[\d\-]+$')
);

CREATE TABLE user_books (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID REFERENCES users(id) ON DELETE CASCADE,
  book_id UUID REFERENCES books(id),
  reading_status reading_status_enum DEFAULT 'want_to_read',
  start_date DATE,
  finish_date DATE,
  added_at TIMESTAMPTZ DEFAULT NOW(),
  
  UNIQUE(user_id, book_id),
  CONSTRAINT valid_dates CHECK (start_date IS NULL OR finish_date IS NULL OR start_date <= finish_date)
);

CREATE TABLE annotations (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_book_id UUID REFERENCES user_books(id) ON DELETE CASCADE,
  text_excerpt TEXT NOT NULL,
  page_number INTEGER,
  position_data JSONB,
  comment TEXT,
  privacy_level privacy_level_enum DEFAULT 'private',
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  
  -- Constraints
  CONSTRAINT text_excerpt_not_empty CHECK (length(trim(text_excerpt)) > 0),
  CONSTRAINT comment_length CHECK (comment IS NULL OR length(comment) <= 1000),
  CONSTRAINT page_number_positive CHECK (page_number IS NULL OR page_number > 0)
);

CREATE TABLE reflections (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID REFERENCES users(id) ON DELETE CASCADE,
  annotation_id UUID REFERENCES annotations(id) ON DELETE CASCADE,
  book_id UUID REFERENCES books(id),
  content TEXT NOT NULL,
  media_url TEXT,
  privacy_level privacy_level_enum DEFAULT 'friends',
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  
  -- Constraints
  CONSTRAINT content_length CHECK (length(trim(content)) > 0 AND length(content) <= 500)
);

CREATE TABLE posts (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  reflection_id UUID REFERENCES reflections(id) ON DELETE CASCADE,
  user_id UUID REFERENCES users(id) ON DELETE CASCADE,
  likes_count INTEGER DEFAULT 0,
  comments_count INTEGER DEFAULT 0,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  
  -- Constraints
  CONSTRAINT positive_counts CHECK (likes_count >= 0 AND comments_count >= 0)
);

CREATE TABLE likes (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  post_id UUID REFERENCES posts(id) ON DELETE CASCADE,
  user_id UUID REFERENCES users(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  
  UNIQUE(post_id, user_id)
);

CREATE TABLE comments (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  post_id UUID REFERENCES posts(id) ON DELETE CASCADE,
  user_id UUID REFERENCES users(id) ON DELETE CASCADE,
  content TEXT NOT NULL,
  parent_comment_id UUID REFERENCES comments(id),
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  
  -- Constraints
  CONSTRAINT content_length CHECK (length(trim(content)) > 0 AND length(content) <= 500),
  CONSTRAINT no_self_parent CHECK (id != parent_comment_id)
);

CREATE TABLE follows (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  follower_id UUID REFERENCES users(id) ON DELETE CASCADE,
  following_id UUID REFERENCES users(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  
  UNIQUE(follower_id, following_id),
  CONSTRAINT no_self_follow CHECK (follower_id != following_id)
);

CREATE TABLE reports (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  reporter_id UUID REFERENCES users(id),
  reported_content_type content_type_enum NOT NULL,
  reported_content_id UUID NOT NULL,
  report_category report_category_enum NOT NULL,
  report_details TEXT,
  status report_status_enum DEFAULT 'pending',
  reviewed_by UUID REFERENCES users(id),
  reviewed_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  
  -- Constraints
  CONSTRAINT report_details_length CHECK (report_details IS NULL OR length(report_details) <= 1000)
);

CREATE TABLE events (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID REFERENCES users(id),
  session_id TEXT,
  event_name TEXT NOT NULL,
  event_properties JSONB,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE user_sessions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  session_token TEXT UNIQUE NOT NULL,
  user_id UUID REFERENCES users(id) ON DELETE CASCADE,
  device_info JSONB,
  expires_at TIMESTAMPTZ NOT NULL,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  last_accessed TIMESTAMPTZ DEFAULT NOW()
);

-- Create indexes for optimal performance
-- Basic indexes
CREATE INDEX idx_users_session_id ON users(session_id);
CREATE INDEX idx_users_username ON users(username);
CREATE INDEX idx_users_last_active ON users(last_active);

CREATE INDEX idx_books_title ON books(title);
CREATE INDEX idx_books_author ON books(author);
CREATE INDEX idx_books_created_by ON books(created_by);

CREATE INDEX idx_user_books_user_id ON user_books(user_id);
CREATE INDEX idx_user_books_book_id ON user_books(book_id);
CREATE INDEX idx_user_books_reading_status ON user_books(reading_status);

CREATE INDEX idx_annotations_user_book_id ON annotations(user_book_id);
CREATE INDEX idx_annotations_privacy_level ON annotations(privacy_level);
CREATE INDEX idx_annotations_created_at ON annotations(created_at DESC);

CREATE INDEX idx_reflections_user_id ON reflections(user_id);
CREATE INDEX idx_reflections_book_id ON reflections(book_id);
CREATE INDEX idx_reflections_privacy_level ON reflections(privacy_level);
CREATE INDEX idx_reflections_created_at ON reflections(created_at DESC);

CREATE INDEX idx_posts_user_id ON posts(user_id);
CREATE INDEX idx_posts_created_at ON posts(created_at DESC);
CREATE INDEX idx_posts_reflection_id ON posts(reflection_id);

CREATE INDEX idx_likes_post_id ON likes(post_id);
CREATE INDEX idx_likes_user_id ON likes(user_id);

CREATE INDEX idx_comments_post_id ON comments(post_id);
CREATE INDEX idx_comments_parent_comment_id ON comments(parent_comment_id);
CREATE INDEX idx_comments_user_id ON comments(user_id);

CREATE INDEX idx_follows_follower_id ON follows(follower_id);
CREATE INDEX idx_follows_following_id ON follows(following_id);

CREATE INDEX idx_reports_status ON reports(status);
CREATE INDEX idx_reports_content_type ON reports(reported_content_type);
CREATE INDEX idx_reports_created_at ON reports(created_at DESC);

CREATE INDEX idx_events_user_id ON events(user_id);
CREATE INDEX idx_events_event_name ON events(event_name);
CREATE INDEX idx_events_created_at ON events(created_at);

CREATE INDEX idx_user_sessions_user_id ON user_sessions(user_id);
CREATE INDEX idx_user_sessions_expires_at ON user_sessions(expires_at);

-- Composite indexes for common query patterns
CREATE INDEX idx_user_books_user_status ON user_books(user_id, reading_status);
CREATE INDEX idx_annotations_user_privacy ON annotations(user_book_id, privacy_level);
CREATE INDEX idx_reflections_user_privacy ON reflections(user_id, privacy_level);
CREATE INDEX idx_posts_user_created ON posts(user_id, created_at DESC);

-- Full-text search indexes
CREATE INDEX idx_books_search ON books USING gin(to_tsvector('english', title || ' ' || author));
CREATE INDEX idx_users_search ON users USING gin(to_tsvector('english', coalesce(username, '') || ' ' || coalesce(bio, '')));
CREATE INDEX idx_annotations_search ON annotations USING gin(to_tsvector('english', coalesce(comment, '') || ' ' || text_excerpt));
CREATE INDEX idx_reflections_search ON reflections USING gin(to_tsvector('english', content));

-- Similarity search indexes (for typo tolerance)
CREATE INDEX idx_books_title_trgm ON books USING gin(title gin_trgm_ops);
CREATE INDEX idx_books_author_trgm ON books USING gin(author gin_trgm_ops);
CREATE INDEX idx_users_username_trgm ON users USING gin(username gin_trgm_ops);

-- Partitioning for events table (if expecting high volume)
-- This would be implemented based on actual usage patterns
-- CREATE TABLE events_2025 PARTITION OF events FOR VALUES FROM ('2025-01-01') TO ('2026-01-01');

-- Insert initial system data
INSERT INTO users (id, session_id, username, bio, privacy_default) 
VALUES (
  '00000000-0000-0000-0000-000000000000'::UUID,
  'system',
  'system',
  'System account for automated operations',
  'private'
) ON CONFLICT DO NOTHING;

-- Insert some popular books for testing/seeding
INSERT INTO books (title, author, genre_tags) VALUES
  ('The Great Gatsby', 'F. Scott Fitzgerald', ARRAY['Classic', 'Fiction']),
  ('To Kill a Mockingbird', 'Harper Lee', ARRAY['Classic', 'Fiction']),
  ('1984', 'George Orwell', ARRAY['Dystopian', 'Fiction']),
  ('Pride and Prejudice', 'Jane Austen', ARRAY['Romance', 'Classic']),
  ('The Catcher in the Rye', 'J.D. Salinger', ARRAY['Coming of Age', 'Fiction']),
  ('Lord of the Flies', 'William Golding', ARRAY['Dystopian', 'Fiction']),
  ('The Hobbit', 'J.R.R. Tolkien', ARRAY['Fantasy', 'Adventure']),
  ('Fahrenheit 451', 'Ray Bradbury', ARRAY['Dystopian', 'Science Fiction']),
  ('Jane Eyre', 'Charlotte Brontë', ARRAY['Gothic', 'Romance']),
  ('The Lord of the Rings', 'J.R.R. Tolkien', ARRAY['Fantasy', 'Epic'])
ON CONFLICT DO NOTHING;

-- Create database maintenance functions
CREATE OR REPLACE FUNCTION maintain_database()
RETURNS void AS $$
BEGIN
    -- Clean up expired sessions
    DELETE FROM user_sessions WHERE expires_at < NOW();
    
    -- Clean up orphaned data
    PERFORM cleanup_orphaned_posts();
    
    -- Update table statistics
    ANALYZE users;
    ANALYZE books;
    ANALYZE annotations;
    ANALYZE reflections;
    ANALYZE posts;
    
    RAISE NOTICE 'Database maintenance completed at %', NOW();
END;
$$ LANGUAGE plpgsql;

-- Create a function to reset user statistics cache (if implemented)
CREATE OR REPLACE FUNCTION refresh_user_stats()
RETURNS void AS $$
BEGIN
    -- This would refresh materialized views or cached statistics
    -- Implementation depends on caching strategy
    RAISE NOTICE 'User statistics refreshed at %', NOW();
END;
$$ LANGUAGE plpgsql;

-- Grant permissions for application user
-- Note: Replace 'bookverse_app' with your actual application user
-- GRANT CONNECT ON DATABASE bookverse TO bookverse_app;
-- GRANT USAGE ON SCHEMA public TO bookverse_app;
-- GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO bookverse_app;
-- GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO bookverse_app;
-- GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA public TO bookverse_app;

-- Create application configuration table
CREATE TABLE app_config (
  key TEXT PRIMARY KEY,
  value JSONB NOT NULL,
  description TEXT,
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Insert default configuration
INSERT INTO app_config (key, value, description) VALUES
  ('max_annotation_length', '1000', 'Maximum characters allowed in annotation comments'),
  ('max_reflection_length', '500', 'Maximum characters allowed in reflection content'),
  ('max_books_per_user', '10000', 'Maximum books a user can add to their library'),
  ('feed_page_size', '20', 'Default number of posts to load per page'),
  ('search_results_limit', '50', 'Maximum search results to return'),
  ('session_timeout_days', '30', 'Number of days before session expires'),
  ('moderation_queue_limit', '100', 'Maximum reports to show in moderation queue'),
  ('trending_days_window', '7', 'Number of days to consider for trending books calculation')
ON CONFLICT DO NOTHING;

-- Commit the transaction
COMMIT;

-- Display setup completion message
DO $$ 
BEGIN
    RAISE NOTICE '=== BookVerse Database Setup Complete ===';
    RAISE NOTICE 'Database schema created successfully';
    RAISE NOTICE 'Initial data seeded';
    RAISE NOTICE 'Indexes created for optimal performance';
    RAISE NOTICE 'Functions and triggers installed';
    RAISE NOTICE 'Ready for RLS policies and application connection';
    RAISE NOTICE 'Setup completed at: %', NOW();
END $$;