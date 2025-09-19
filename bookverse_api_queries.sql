-- BookVerse API Queries
-- Common database operations for application layer

-- User Management Queries

-- Create new user session
INSERT INTO users (session_id, username, bio, privacy_default)
VALUES ($1, $2, $3, $4)
RETURNING id, session_id, username, bio, avatar_url, privacy_default, created_at;

-- Get user by session ID
SELECT id, session_id, username, bio, avatar_url, privacy_default, created_at, last_active
FROM users
WHERE session_id = $1;

-- Update user profile
UPDATE users
SET username = COALESCE($2, username),
    bio = COALESCE($3, bio),
    avatar_url = COALESCE($4, avatar_url),
    privacy_default = COALESCE($5, privacy_default)
WHERE id = $1
RETURNING id, username, bio, avatar_url, privacy_default;

-- Get user statistics
SELECT get_user_reading_stats($1) as stats;

-- Book Management Queries

-- Add new book
INSERT INTO books (title, author, isbn, cover_url, genre_tags, created_by)
VALUES ($1, $2, $3, $4, $5, $6)
RETURNING id, title, author, isbn, cover_url, genre_tags, created_at;

-- Search books
SELECT id, title, author, isbn, cover_url, genre_tags
FROM books
WHERE to_tsvector('english', title || ' ' || author) @@ plainto_tsquery('english', $1)
ORDER BY ts_rank(to_tsvector('english', title || ' ' || author), plainto_tsquery('english', $1)) DESC
LIMIT $2;

-- Get book details
SELECT id, title, author, isbn, cover_url, genre_tags, created_at
FROM books
WHERE id = $1;

-- User Library Queries

-- Add book to user library
INSERT INTO user_books (user_id, book_id, reading_status)
VALUES ($1, $2, $3)
ON CONFLICT (user_id, book_id) 
DO UPDATE SET reading_status = EXCLUDED.reading_status
RETURNING id, user_id, book_id, reading_status, added_at;

-- Get user's library
SELECT ub.id, ub.reading_status, ub.start_date, ub.finish_date, ub.added_at,
       b.id as book_id, b.title, b.author, b.cover_url, b.genre_tags,
       COUNT(a.id) as annotation_count
FROM user_books ub
JOIN books b ON b.id = ub.book_id
LEFT JOIN annotations a ON a.user_book_id = ub.id
WHERE ub.user_id = $1
AND ($2 IS NULL OR ub.reading_status = $2)
GROUP BY ub.id, b.id
ORDER BY ub.added_at DESC
LIMIT $3 OFFSET $4;

-- Update reading status
UPDATE user_books
SET reading_status = $3,
    start_date = CASE WHEN $3 = 'reading' AND start_date IS NULL THEN CURRENT_DATE ELSE start_date END,
    finish_date = CASE WHEN $3 = 'finished' THEN CURRENT_DATE ELSE NULL END
WHERE user_id = $1 AND book_id = $2
RETURNING id, reading_status, start_date, finish_date;

-- Annotation Queries

-- Create annotation
INSERT INTO annotations (user_book_id, text_excerpt, page_number, position_data, comment, privacy_level)
VALUES ($1, $2, $3, $4, $5, $6)
RETURNING id, user_book_id, text_excerpt, page_number, comment, privacy_level, created_at;

-- Get annotations for a book
SELECT a.id, a.text_excerpt, a.page_number, a.position_data, a.comment, a.privacy_level, a.created_at,
       b.title as book_title, b.author as book_author
FROM annotations a
JOIN user_books ub ON ub.id = a.user_book_id
JOIN books b ON b.id = ub.book_id
WHERE ub.user_id = $1 AND ub.book_id = $2
ORDER BY a.page_number, a.created_at;

-- Update annotation
UPDATE annotations
SET text_excerpt = COALESCE($2, text_excerpt),
    page_number = COALESCE($3, page_number),
    position_data = COALESCE($4, position_data),
    comment = COALESCE($5, comment),
    privacy_level = COALESCE($6, privacy_level),
    updated_at = NOW()
WHERE id = $1
RETURNING id, text_excerpt, page_number, comment, privacy_level, updated_at;

-- Delete annotation
DELETE FROM annotations WHERE id = $1;

-- Get user's all annotations with privacy filter
SELECT a.id, a.text_excerpt, a.page_number, a.comment, a.privacy_level, a.created_at,
       b.title as book_title, b.author as book_author, b.cover_url
FROM annotations a
JOIN user_books ub ON ub.id = a.user_book_id
JOIN books b ON b.id = ub.book_id
WHERE ub.user_id = $1
AND ($2 IS NULL OR a.privacy_level = $2)
ORDER BY a.created_at DESC
LIMIT $3 OFFSET $4;

-- Reflection Queries

-- Create reflection from annotation
INSERT INTO reflections (user_id, annotation_id, book_id, content, media_url, privacy_level)
VALUES ($1, $2, $3, $4, $5, $6)
RETURNING id, user_id, annotation_id, book_id, content, media_url, privacy_level, created_at;

-- Get user's reflections
SELECT r.id, r.content, r.media_url, r.privacy_level, r.created_at,
       b.title as book_title, b.author as book_author, b.cover_url,
       a.text_excerpt as annotation_excerpt,
       COALESCE(p.likes_count, 0) as likes_count,
       COALESCE(p.comments_count, 0) as comments_count
FROM reflections r
JOIN books b ON b.id = r.book_id
LEFT JOIN annotations a ON a.id = r.annotation_id
LEFT JOIN posts p ON p.reflection_id = r.id
WHERE r.user_id = $1
ORDER BY r.created_at DESC
LIMIT $2 OFFSET $3;

-- Update reflection
UPDATE reflections
SET content = COALESCE($2, content),
    media_url = COALESCE($3, media_url),
    privacy_level = COALESCE($4, privacy_level),
    updated_at = NOW()
WHERE id = $1 AND user_id = $5
RETURNING id, content, media_url, privacy_level, updated_at;

-- Delete reflection
DELETE FROM reflections WHERE id = $1 AND user_id = $2;

-- Social Feed Queries

-- Get social feed (using function)
SELECT * FROM get_user_feed($1, $2, $3);

-- Get single post details
SELECT p.id as post_id, p.reflection_id, p.user_id, p.likes_count, p.comments_count, p.created_at,
       u.username, u.avatar_url,
       r.content as reflection_content, r.media_url,
       b.id as book_id, b.title as book_title, b.author as book_author, b.cover_url,
       a.text_excerpt as annotation_excerpt,
       EXISTS(SELECT 1 FROM likes l WHERE l.post_id = p.id AND l.user_id = $2) as user_has_liked
FROM posts p
JOIN reflections r ON r.id = p.reflection_id
JOIN users u ON u.id = p.user_id
JOIN books b ON b.id = r.book_id
LEFT JOIN annotations a ON a.id = r.annotation_id
WHERE p.id = $1;

-- Social Interaction Queries

-- Like a post
INSERT INTO likes (post_id, user_id)
VALUES ($1, $2)
ON CONFLICT (post_id, user_id) DO NOTHING
RETURNING id, created_at;

-- Unlike a post
DELETE FROM likes
WHERE post_id = $1 AND user_id = $2
RETURNING id;

-- Add comment to post
INSERT INTO comments (post_id, user_id, content, parent_comment_id)
VALUES ($1, $2, $3, $4)
RETURNING id, post_id, user_id, content, parent_comment_id, created_at;

-- Get comments for post
SELECT c.id, c.content, c.parent_comment_id, c.created_at,
       u.username, u.avatar_url,
       (SELECT COUNT(*) FROM comments child WHERE child.parent_comment_id = c.id) as reply_count
FROM comments c
JOIN users u ON u.id = c.user_id
WHERE c.post_id = $1
ORDER BY c.created_at ASC;

-- Update comment
UPDATE comments
SET content = $2, updated_at = NOW()
WHERE id = $1 AND user_id = $3
RETURNING id, content, updated_at;

-- Delete comment
DELETE FROM comments WHERE id = $1 AND user_id = $2;

-- Follow/Unfollow Queries

-- Follow a user
INSERT INTO follows (follower_id, following_id)
VALUES ($1, $2)
ON CONFLICT (follower_id, following_id) DO NOTHING
RETURNING id, created_at;

-- Unfollow a user
DELETE FROM follows
WHERE follower_id = $1 AND following_id = $2
RETURNING id;

-- Get user's followers
SELECT f.follower_id, u.username, u.avatar_url, f.created_at
FROM follows f
JOIN users u ON u.id = f.follower_id
WHERE f.following_id = $1
ORDER BY f.created_at DESC
LIMIT $2 OFFSET $3;

-- Get users that user is following
SELECT f.following_id, u.username, u.avatar_url, f.created_at
FROM follows f
JOIN users u ON u.id = f.following_id
WHERE f.follower_id = $1
ORDER BY f.created_at DESC
LIMIT $2 OFFSET $3;

-- Check if user is following another user
SELECT EXISTS(
    SELECT 1 FROM follows
    WHERE follower_id = $1 AND following_id = $2
) as is_following;

-- Search and Discovery Queries

-- Search users
SELECT id, username, bio, avatar_url,
       (SELECT COUNT(*) FROM follows WHERE following_id = users.id) as followers_count,
       EXISTS(SELECT 1 FROM follows WHERE follower_id = $2 AND following_id = users.id) as is_following
FROM users
WHERE username ILIKE '%' || $1 || '%'
   OR bio ILIKE '%' || $1 || '%'
ORDER BY 
    CASE WHEN username ILIKE $1 || '%' THEN 1 ELSE 2 END,
    followers_count DESC
LIMIT $3;

-- Content search (using function)
SELECT * FROM search_content($1, $2, $3);

-- Get trending books (most annotated recently)
SELECT b.id, b.title, b.author, b.cover_url,
       COUNT(a.id) as recent_annotation_count,
       COUNT(DISTINCT ub.user_id) as unique_readers
FROM books b
JOIN user_books ub ON ub.book_id = b.id
LEFT JOIN annotations a ON a.user_book_id = ub.id 
    AND a.created_at >= NOW() - INTERVAL '7 days'
GROUP BY b.id
HAVING COUNT(a.id) > 0
ORDER BY recent_annotation_count DESC, unique_readers DESC
LIMIT $1;

-- Content Moderation Queries

-- Report content
INSERT INTO reports (reporter_id, reported_content_type, reported_content_id, report_category, report_details)
VALUES ($1, $2, $3, $4, $5)
RETURNING id, created_at;

-- Get reports (for moderators)
SELECT r.id, r.reported_content_type, r.reported_content_id, r.report_category, 
       r.report_details, r.status, r.created_at,
       u.username as reporter_username
FROM reports r
JOIN users u ON u.id = r.reporter_id
WHERE ($1 IS NULL OR r.status = $1)
ORDER BY r.created_at DESC
LIMIT $2 OFFSET $3;

-- Update report status
UPDATE reports
SET status = $2, reviewed_by = $3, reviewed_at = NOW()
WHERE id = $1
RETURNING id, status, reviewed_at;

-- Analytics Queries

-- Track user event
INSERT INTO events (user_id, session_id, event_name, event_properties)
VALUES ($1, $2, $3, $4);

-- Get user activity metrics
SELECT 
    DATE_TRUNC('day', created_at) as date,
    COUNT(*) as event_count
FROM events
WHERE user_id = $1
    AND created_at >= $2
    AND created_at <= $3
    AND ($4 IS NULL OR event_name = $4)
GROUP BY DATE_TRUNC('day', created_at)
ORDER BY date DESC;

-- Get platform metrics summary
SELECT 
    (SELECT COUNT(*) FROM users WHERE created_at >= $1) as new_users,
    (SELECT COUNT(*) FROM annotations WHERE created_at >= $1) as new_annotations,
    (SELECT COUNT(*) FROM reflections WHERE created_at >= $1) as new_reflections,
    (SELECT COUNT(*) FROM posts WHERE created_at >= $1) as new_posts,
    (SELECT COUNT(DISTINCT user_id) FROM events WHERE created_at >= $1) as active_users;

-- Data Maintenance Queries

-- Clean up expired sessions
DELETE FROM user_sessions
WHERE expires_at < NOW();

-- Run cleanup function for orphaned data
SELECT cleanup_orphaned_posts();

-- Update reading statistics (could be run periodically)
UPDATE user_books
SET finish_date = CURRENT_DATE
WHERE reading_status = 'finished' AND finish_date IS NULL;