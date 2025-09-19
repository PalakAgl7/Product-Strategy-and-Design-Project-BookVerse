-- BookVerse Sample Data and Test Queries
-- Use this for development, testing, and demonstration

-- Sample user data for testing
INSERT INTO users (session_id, username, bio, privacy_default) VALUES
  ('session_001', 'bookworm_sarah', 'Literature PhD student who loves discussing classic novels and contemporary fiction. Always looking for book recommendations!', 'friends'),
  ('session_002', 'reading_enthusiast', 'Book club organizer and avid reader. I enjoy sharing thoughts about books and connecting with fellow readers.', 'public'),
  ('session_003', 'literary_critic', 'Professional book reviewer and literary analyst. Passionate about discovering new authors and hidden gems.', 'public'),
  ('session_004', 'casual_reader', 'Reading for fun and relaxation. Mostly into mysteries and thrillers, but open to trying new genres.', 'friends'),
  ('session_005', 'academic_reader', 'Professor focusing on 19th century literature. Interested in historical context and literary analysis.', 'friends')
ON CONFLICT (session_id) DO NOTHING;

-- Get user IDs for sample data
DO $$ 
DECLARE
    sarah_id UUID;
    enthusiast_id UUID;
    critic_id UUID;
    casual_id UUID;
    academic_id UUID;
    gatsby_id UUID;
    mockingbird_id UUID;
    orwell_id UUID;
    austen_id UUID;
BEGIN
    -- Get user IDs
    SELECT id INTO sarah_id FROM users WHERE username = 'bookworm_sarah';
    SELECT id INTO enthusiast_id FROM users WHERE username = 'reading_enthusiast';
    SELECT id INTO critic_id FROM users WHERE username = 'literary_critic';
    SELECT id INTO casual_id FROM users WHERE username = 'casual_reader';
    SELECT id INTO academic_id FROM users WHERE username = 'academic_reader';
    
    -- Get book IDs
    SELECT id INTO gatsby_id FROM books WHERE title = 'The Great Gatsby';
    SELECT id INTO mockingbird_id FROM books WHERE title = 'To Kill a Mockingbird';
    SELECT id INTO orwell_id FROM books WHERE title = '1984';
    SELECT id INTO austen_id FROM books WHERE title = 'Pride and Prejudice';
    
    -- Add books to users' libraries
    INSERT INTO user_books (user_id, book_id, reading_status, start_date) VALUES
      (sarah_id, gatsby_id, 'finished', '2024-01-15'),
      (sarah_id, mockingbird_id, 'reading', '2024-02-01'),
      (sarah_id, orwell_id, 'want_to_read', NULL),
      (enthusiast_id, gatsby_id, 'finished', '2024-01-10'),
      (enthusiast_id, austen_id, 'reading', '2024-01-20'),
      (critic_id, orwell_id, 'finished', '2024-01-05'),
      (critic_id, gatsby_id, 'finished', '2024-02-01'),
      (casual_id, mockingbird_id, 'reading', '2024-02-05'),
      (academic_id, austen_id, 'finished', '2024-01-01')
    ON CONFLICT (user_id, book_id) DO NOTHING;

    -- Add sample annotations
    INSERT INTO annotations (user_book_id, text_excerpt, page_number, comment, privacy_level) VALUES
      (
        (SELECT id FROM user_books WHERE user_id = sarah_id AND book_id = gatsby_id),
        'So we beat on, boats against the current, borne back ceaselessly into the past.',
        180,
        'This ending is so hauntingly beautiful. Fitzgerald captures the futility of chasing the American Dream while being trapped by our past.',
        'public'
      ),
      (
        (SELECT id FROM user_books WHERE user_id = sarah_id AND book_id = gatsby_id),
        'Gatsby believed in the green light, the orgastic future that year by year recedes before us.',
        179,
        'The green light as a symbol of hope and desire - but also the impossibility of recapturing the past.',
        'friends'
      ),
      (
        (SELECT id FROM user_books WHERE user_id = enthusiast_id AND book_id = gatsby_id),
        'And so with the sunshine and the great bursts of leaves growing on the trees...',
        4,
        'Love how Fitzgerald sets up the contrast between appearance and reality right from the beginning.',
        'public'
      ),
      (
        (SELECT id FROM user_books WHERE user_id = critic_id AND book_id = orwell_id),
        'War is peace. Freedom is slavery. Ignorance is strength.',
        4,
        'The perfect distillation of totalitarian doublethink. More relevant today than ever.',
        'public'
      ),
      (
        (SELECT id FROM user_books WHERE user_id = casual_id AND book_id = mockingbird_id),
        'You never really understand a person until you consider things from his point of view.',
        30,
        'Such wise advice from Atticus. This book teaches so much about empathy and understanding.',
        'friends'
      );

    -- Add sample reflections
    INSERT INTO reflections (user_id, annotation_id, book_id, content, privacy_level) VALUES
      (
        sarah_id,
        (SELECT id FROM annotations WHERE comment LIKE '%hauntingly beautiful%'),
        gatsby_id,
        'Just finished The Great Gatsby and I cannot stop thinking about this ending. The way Fitzgerald writes about the impossibility of escaping our past feels so relevant to modern life. Anyone else feel completely devastated by this book?',
        'public'
      ),
      (
        enthusiast_id,
        (SELECT id FROM annotations WHERE comment LIKE '%appearance and reality%'),
        gatsby_id,
        'Starting my book club discussion prep for Gatsby. The opening passages are so rich with symbolism. Fitzgerald was a master at layering meaning. What did everyone else think of the narrator''s reliability?',
        'friends'
      ),
      (
        critic_id,
        (SELECT id FROM annotations WHERE comment LIKE '%totalitarian doublethink%'),
        orwell_id,
        '1984 hits differently every time I reread it. The concept of doublethink is terrifyingly prescient. Orwell understood how language could be weaponized to control thought itself. A must-read for understanding modern politics.',
        'public'
      );

    -- Create social connections
    INSERT INTO follows (follower_id, following_id) VALUES
      (sarah_id, enthusiast_id),
      (sarah_id, critic_id),
      (enthusiast_id, sarah_id),
      (enthusiast_id, critic_id),
      (critic_id, sarah_id),
      (casual_id, sarah_id),
      (casual_id, enthusiast_id),
      (academic_id, critic_id)
    ON CONFLICT (follower_id, following_id) DO NOTHING;

    -- Add some likes and comments (posts are created automatically via triggers)
    INSERT INTO likes (post_id, user_id)
    SELECT p.id, enthusiast_id
    FROM posts p
    JOIN reflections r ON r.id = p.reflection_id
    WHERE r.user_id = sarah_id;

    INSERT INTO likes (post_id, user_id)
    SELECT p.id, sarah_id
    FROM posts p
    JOIN reflections r ON r.id = p.reflection_id
    WHERE r.user_id = critic_id;

    -- Add sample comments
    INSERT INTO comments (post_id, user_id, content) VALUES
      (
        (SELECT p.id FROM posts p JOIN reflections r ON r.id = p.reflection_id WHERE r.content LIKE '%devastated by this book%'),
        enthusiast_id,
        'YES! That ending destroyed me emotionally. The symbolism of the green light throughout the book makes it even more powerful.'
      ),
      (
        (SELECT p.id FROM posts p JOIN reflections r ON r.id = p.reflection_id WHERE r.content LIKE '%narrator''s reliability%'),
        sarah_id,
        'Great point! Nick''s bias toward Gatsby definitely colors our perception. I wonder how different the story would be from another perspective.'
      );

    RAISE NOTICE 'Sample data inserted successfully!';
END $$;

-- Test queries to verify data and functionality

-- Query 1: Get a user's complete library with annotation counts
SELECT 
    b.title,
    b.author,
    ub.reading_status,
    ub.start_date,
    ub.finish_date,
    COUNT(a.id) as annotation_count,
    COUNT(CASE WHEN a.privacy_level = 'public' THEN 1 END) as public_annotations
FROM user_books ub
JOIN books b ON b.id = ub.book_id
LEFT JOIN annotations a ON a.user_book_id = ub.id
WHERE ub.user_id = (SELECT id FROM users WHERE username = 'bookworm_sarah')
GROUP BY b.id, b.title, b.author, ub.reading_status, ub.start_date, ub.finish_date
ORDER BY ub.added_at DESC;

-- Query 2: Get social feed for a specific user
SELECT 
    u.username,
    b.title as book_title,
    LEFT(r.content, 100) || '...' as reflection_preview,
    p.likes_count,
    p.comments_count,
    p.created_at
FROM posts p
JOIN reflections r ON r.id = p.reflection_id
JOIN users u ON u.id = p.user_id
JOIN books b ON b.id = r.book_id
WHERE r.privacy_level = 'public' 
   OR (r.privacy_level = 'friends' AND p.user_id IN (
       SELECT following_id FROM follows WHERE follower_id = (SELECT id FROM users WHERE username = 'bookworm_sarah')
   ))
ORDER BY p.created_at DESC
LIMIT 10;

-- Query 3: Find popular books (most annotated)
SELECT 
    b.title,
    b.author,
    COUNT(DISTINCT ub.user_id) as readers_count,
    COUNT(a.id) as total_annotations,
    COUNT(CASE WHEN a.privacy_level = 'public' THEN 1 END) as public_annotations
FROM books b
JOIN user_books ub ON ub.book_id = b.id
LEFT JOIN annotations a ON a.user_book_id = ub.id
GROUP BY b.id, b.title, b.author
HAVING COUNT(a.id) > 0
ORDER BY total_annotations DESC, readers_count DESC;

-- Query 4: Get user's reading statistics
SELECT 
    u.username,
    COUNT(CASE WHEN ub.reading_status = 'finished' THEN 1 END) as books_finished,
    COUNT(CASE WHEN ub.reading_status = 'reading' THEN 1 END) as books_reading,
    COUNT(CASE WHEN ub.reading_status = 'want_to_read' THEN 1 END) as books_want_to_read,
    COUNT(a.id) as total_annotations,
    COUNT(r.id) as total_reflections,
    COUNT(CASE WHEN r.privacy_level = 'public' THEN 1 END) as public_reflections,
    (SELECT COUNT(*) FROM follows WHERE following_id = u.id) as followers,
    (SELECT COUNT(*) FROM follows WHERE follower_id = u.id) as following
FROM users u
LEFT JOIN user_books ub ON ub.user_id = u.id
LEFT JOIN annotations a ON a.user_book_id = ub.id
LEFT JOIN reflections r ON r.user_id = u.id
WHERE u.username = 'bookworm_sarah'
GROUP BY u.id, u.username;

-- Query 5: Search for content
SELECT 
    'book' as content_type,
    b.title as result_title,
    b.author as result_subtitle,
    ts_rank(to_tsvector('english', b.title || ' ' || b.author), plainto_tsquery('english', 'gatsby')) as relevance
FROM books b
WHERE to_tsvector('english', b.title || ' ' || b.author) @@ plainto_tsquery('english', 'gatsby')

UNION ALL

SELECT 
    'annotation' as content_type,
    b.title || ' - ' || u.username as result_title,
    LEFT(a.comment, 100) as result_subtitle,
    ts_rank(to_tsvector('english', a.comment || ' ' || a.text_excerpt), plainto_tsquery('english', 'gatsby')) as relevance
FROM annotations a
JOIN user_books ub ON ub.id = a.user_book_id
JOIN books b ON b.id = ub.book_id
JOIN users u ON u.id = ub.user_id
WHERE to_tsvector('english', a.comment || ' ' || a.text_excerpt) @@ plainto_tsquery('english', 'gatsby')
    AND a.privacy_level = 'public'

ORDER BY relevance DESC;

-- Query 6: Get trending discussions (most engaged posts recently)
SELECT 
    u.username,
    b.title as book_title,
    LEFT(r.content, 150) as reflection_content,
    p.likes_count,
    p.comments_count,
    (p.likes_count + p.comments_count * 2) as engagement_score,
    p.created_at
FROM posts p
JOIN reflections r ON r.id = p.reflection_id
JOIN users u ON u.id = p.user_id
JOIN books b ON b.id = r.book_id
WHERE p.created_at >= NOW() - INTERVAL '7 days'
    AND (p.likes_count + p.comments_count) > 0
ORDER BY engagement_score DESC, p.created_at DESC
LIMIT 10;

-- Query 7: Check data integrity
SELECT 
    'Users' as table_name, COUNT(*) as record_count FROM users
UNION ALL
SELECT 'Books', COUNT(*) FROM books
UNION ALL
SELECT 'User Books', COUNT(*) FROM user_books
UNION ALL
SELECT 'Annotations', COUNT(*) FROM annotations
UNION ALL
SELECT 'Reflections', COUNT(*) FROM reflections
UNION ALL
SELECT 'Posts', COUNT(*) FROM posts
UNION ALL
SELECT 'Likes', COUNT(*) FROM likes
UNION ALL
SELECT 'Comments', COUNT(*) FROM comments
UNION ALL
SELECT 'Follows', COUNT(*) FROM follows;

-- Query 8: Privacy level distribution
SELECT 
    'Annotations' as content_type,
    privacy_level,
    COUNT(*) as count,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) as percentage
FROM annotations
GROUP BY privacy_level

UNION ALL

SELECT 
    'Reflections' as content_type,
    privacy_level,
    COUNT(*) as count,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) as percentage
FROM reflections
GROUP BY privacy_level

ORDER BY content_type, privacy_level;

-- Performance test queries

-- Test 1: Feed loading performance
EXPLAIN ANALYZE
SELECT * FROM get_user_feed(
    (SELECT id FROM users WHERE username = 'bookworm_sarah'),
    20,
    0
);

-- Test 2: Search performance
EXPLAIN ANALYZE
SELECT * FROM search_content(
    'american dream',
    (SELECT id FROM users WHERE username = 'bookworm_sarah'),
    10
);

-- Test 3: User stats performance
EXPLAIN ANALYZE
SELECT get_user_reading_stats((SELECT id FROM users WHERE username = 'bookworm_sarah'));

-- Data validation queries

-- Check for orphaned records
SELECT 'Orphaned user_books' as issue, COUNT(*) as count
FROM user_books ub
LEFT JOIN users u ON u.id = ub.user_id
LEFT JOIN books b ON b.id = ub.book_id
WHERE u.id IS NULL OR b.id IS NULL

UNION ALL

SELECT 'Orphaned annotations', COUNT(*)
FROM annotations a
LEFT JOIN user_books ub ON ub.id = a.user_book_id
WHERE ub.id IS NULL

UNION ALL

SELECT 'Orphaned reflections', COUNT(*)
FROM reflections r
LEFT JOIN users u ON u.id = r.user_id
LEFT JOIN books b ON b.id = r.book_id
WHERE u.id IS NULL OR b.id IS NULL

UNION ALL

SELECT 'Orphaned posts', COUNT(*)
FROM posts p
LEFT JOIN reflections r ON r.id = p.reflection_id
WHERE r.id IS NULL;

-- Check constraint violations (should return 0 for all)
SELECT 'Invalid usernames' as issue, COUNT(*) as violations
FROM users 
WHERE username IS NOT NULL AND (length(username) < 3 OR length(username) > 30 OR username !~ '^[a-zA-Z0-9_]+$')

UNION ALL

SELECT 'Empty book titles', COUNT(*)
FROM books
WHERE length(trim(title)) = 0

UNION ALL

SELECT 'Invalid page numbers', COUNT(*)
FROM annotations
WHERE page_number IS NOT NULL AND page_number <= 0

UNION ALL

SELECT 'Long comments', COUNT(*)
FROM annotations
WHERE comment IS NOT NULL AND length(comment) > 1000;

-- Database statistics
SELECT 
    schemaname,
    tablename,
    n_tup_ins as inserts,
    n_tup_upd as updates,
    n_tup_del as deletes,
    n_live_tup as live_rows,
    n_dead_tup as dead_rows
FROM pg_stat_user_tables
WHERE schemaname = 'public'
ORDER BY n_live_tup DESC;