-- BookVerse Database Functions and Triggers
-- Business logic and automated updates

-- Function to update timestamps on record changes
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Function to automatically update like counts on posts
CREATE OR REPLACE FUNCTION update_post_likes_count()
RETURNS TRIGGER AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        UPDATE posts 
        SET likes_count = likes_count + 1,
            updated_at = NOW()
        WHERE id = NEW.post_id;
        RETURN NEW;
    ELSIF TG_OP = 'DELETE' THEN
        UPDATE posts 
        SET likes_count = GREATEST(likes_count - 1, 0),
            updated_at = NOW()
        WHERE id = OLD.post_id;
        RETURN OLD;
    END IF;
    RETURN NULL;
END;
$$ LANGUAGE plpgsql;

-- Function to automatically update comment counts on posts
CREATE OR REPLACE FUNCTION update_post_comments_count()
RETURNS TRIGGER AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        UPDATE posts 
        SET comments_count = comments_count + 1,
            updated_at = NOW()
        WHERE id = NEW.post_id;
        RETURN NEW;
    ELSIF TG_OP = 'DELETE' THEN
        UPDATE posts 
        SET comments_count = GREATEST(comments_count - 1, 0),
            updated_at = NOW()
        WHERE id = OLD.post_id;
        RETURN OLD;
    END IF;
    RETURN NULL;
END;
$$ LANGUAGE plpgsql;

-- Function to create a post when a reflection is made public or friends-only
CREATE OR REPLACE FUNCTION create_post_from_reflection()
RETURNS TRIGGER AS $$
BEGIN
    -- Only create post for public or friends-only reflections
    IF NEW.privacy_level IN ('public', 'friends') THEN
        -- Check if post already exists
        IF NOT EXISTS (SELECT 1 FROM posts WHERE reflection_id = NEW.id) THEN
            INSERT INTO posts (reflection_id, user_id, created_at)
            VALUES (NEW.id, NEW.user_id, NEW.created_at);
        END IF;
    ELSE
        -- Remove post if reflection becomes private
        DELETE FROM posts WHERE reflection_id = NEW.id;
    END IF;
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Function to update user's last active timestamp
CREATE OR REPLACE FUNCTION update_user_last_active()
RETURNS TRIGGER AS $$
BEGIN
    UPDATE users 
    SET last_active = NOW()
    WHERE id = NEW.user_id;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Function to validate annotation privacy doesn't exceed user book privacy
CREATE OR REPLACE FUNCTION validate_annotation_privacy()
RETURNS TRIGGER AS $$
DECLARE
    user_privacy_default TEXT;
BEGIN
    -- Get the user's privacy default
    SELECT u.privacy_default INTO user_privacy_default
    FROM users u
    JOIN user_books ub ON ub.user_id = u.id
    WHERE ub.id = NEW.user_book_id;
    
    -- Ensure annotation privacy doesn't exceed user's comfort level
    IF user_privacy_default = 'private' AND NEW.privacy_level != 'private' THEN
        NEW.privacy_level := 'private';
    ELSIF user_privacy_default = 'friends' AND NEW.privacy_level = 'public' THEN
        NEW.privacy_level := 'friends';
    END IF;
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Function to clean up orphaned data
CREATE OR REPLACE FUNCTION cleanup_orphaned_posts()
RETURNS void AS $$
BEGIN
    -- Remove posts that reference deleted reflections
    DELETE FROM posts 
    WHERE reflection_id NOT IN (SELECT id FROM reflections);
    
    -- Remove likes on deleted posts
    DELETE FROM likes 
    WHERE post_id NOT IN (SELECT id FROM posts);
    
    -- Remove comments on deleted posts
    DELETE FROM comments 
    WHERE post_id NOT IN (SELECT id FROM posts);
    
    -- Remove orphaned child comments
    DELETE FROM comments 
    WHERE parent_comment_id IS NOT NULL 
    AND parent_comment_id NOT IN (SELECT id FROM comments);
END;
$$ LANGUAGE plpgsql;

-- Function to get user's reading statistics
CREATE OR REPLACE FUNCTION get_user_reading_stats(user_uuid UUID)
RETURNS JSON AS $$
DECLARE
    stats JSON;
BEGIN
    SELECT json_build_object(
        'books_added', (
            SELECT COUNT(*) FROM user_books 
            WHERE user_id = user_uuid
        ),
        'books_reading', (
            SELECT COUNT(*) FROM user_books 
            WHERE user_id = user_uuid AND reading_status = 'reading'
        ),
        'books_finished', (
            SELECT COUNT(*) FROM user_books 
            WHERE user_id = user_uuid AND reading_status = 'finished'
        ),
        'annotations_created', (
            SELECT COUNT(*) FROM annotations a
            JOIN user_books ub ON ub.id = a.user_book_id
            WHERE ub.user_id = user_uuid
        ),
        'reflections_shared', (
            SELECT COUNT(*) FROM reflections 
            WHERE user_id = user_uuid
        ),
        'followers_count', (
            SELECT COUNT(*) FROM follows 
            WHERE following_id = user_uuid
        ),
        'following_count', (
            SELECT COUNT(*) FROM follows 
            WHERE follower_id = user_uuid
        )
    ) INTO stats;
    
    RETURN stats;
END;
$$ LANGUAGE plpgsql;

-- Function to get social feed for user (with pagination)
CREATE OR REPLACE FUNCTION get_user_feed(
    user_uuid UUID, 
    limit_count INTEGER DEFAULT 20, 
    offset_count INTEGER DEFAULT 0
)
RETURNS TABLE (
    post_id UUID,
    reflection_id UUID,
    user_id UUID,
    username TEXT,
    avatar_url TEXT,
    book_id UUID,
    book_title TEXT,
    book_author TEXT,
    book_cover_url TEXT,
    annotation_excerpt TEXT,
    reflection_content TEXT,
    likes_count INTEGER,
    comments_count INTEGER,
    user_has_liked BOOLEAN,
    created_at TIMESTAMPTZ
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        p.id as post_id,
        p.reflection_id,
        p.user_id,
        u.username,
        u.avatar_url,
        r.book_id,
        b.title as book_title,
        b.author as book_author,
        b.cover_url as book_cover_url,
        LEFT(a.text_excerpt, 100) as annotation_excerpt,
        r.content as reflection_content,
        p.likes_count,
        p.comments_count,
        EXISTS(SELECT 1 FROM likes l WHERE l.post_id = p.id AND l.user_id = user_uuid) as user_has_liked,
        p.created_at
    FROM posts p
    JOIN reflections r ON r.id = p.reflection_id
    JOIN users u ON u.id = p.user_id
    JOIN books b ON b.id = r.book_id
    LEFT JOIN annotations a ON a.id = r.annotation_id
    WHERE 
        -- Show public posts or posts from followed users
        (r.privacy_level = 'public' OR 
         (r.privacy_level = 'friends' AND is_following(user_uuid, p.user_id)))
    ORDER BY p.created_at DESC
    LIMIT limit_count
    OFFSET offset_count;
END;
$$ LANGUAGE plpgsql;

-- Function for full-text search across books and annotations
CREATE OR REPLACE FUNCTION search_content(
    search_query TEXT,
    user_uuid UUID,
    limit_count INTEGER DEFAULT 10
)
RETURNS TABLE (
    content_type TEXT,
    content_id UUID,
    title TEXT,
    excerpt TEXT,
    relevance REAL
) AS $$
BEGIN
    RETURN QUERY
    -- Search books
    SELECT 
        'book'::TEXT as content_type,
        b.id as content_id,
        b.title || ' by ' || b.author as title,
        LEFT(b.title || ' by ' || b.author, 200) as excerpt,
        ts_rank(to_tsvector('english', b.title || ' ' || b.author), plainto_tsquery('english', search_query)) as relevance
    FROM books b
    WHERE to_tsvector('english', b.title || ' ' || b.author) @@ plainto_tsquery('english', search_query)
    
    UNION ALL
    
    -- Search annotations (respecting privacy)
    SELECT 
        'annotation'::TEXT as content_type,
        a.id as content_id,
        b.title as title,
        LEFT(a.comment || ' - ' || a.text_excerpt, 200) as excerpt,
        ts_rank(to_tsvector('english', coalesce(a.comment, '') || ' ' || a.text_excerpt), plainto_tsquery('english', search_query)) as relevance
    FROM annotations a
    JOIN user_books ub ON ub.id = a.user_book_id
    JOIN books b ON b.id = ub.book_id
    WHERE 
        to_tsvector('english', coalesce(a.comment, '') || ' ' || a.text_excerpt) @@ plainto_tsquery('english', search_query)
        AND (
            ub.user_id = user_uuid OR -- own annotations
            a.privacy_level = 'public' OR
            (a.privacy_level = 'friends' AND is_following(user_uuid, ub.user_id))
        )
    
    ORDER BY relevance DESC
    LIMIT limit_count;
END;
$$ LANGUAGE plpgsql;

-- Create triggers

-- Trigger to update updated_at timestamps
CREATE TRIGGER update_annotations_updated_at 
    BEFORE UPDATE ON annotations 
    FOR EACH ROW 
    EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_reflections_updated_at 
    BEFORE UPDATE ON reflections 
    FOR EACH ROW 
    EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_posts_updated_at 
    BEFORE UPDATE ON posts 
    FOR EACH ROW 
    EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_comments_updated_at 
    BEFORE UPDATE ON comments 
    FOR EACH ROW 
    EXECUTE FUNCTION update_updated_at_column();

-- Trigger to update post engagement counts
CREATE TRIGGER update_likes_count_trigger
    AFTER INSERT OR DELETE ON likes
    FOR EACH ROW
    EXECUTE FUNCTION update_post_likes_count();

CREATE TRIGGER update_comments_count_trigger
    AFTER INSERT OR DELETE ON comments
    FOR EACH ROW
    EXECUTE FUNCTION update_post_comments_count();

-- Trigger to automatically create/remove posts when reflection privacy changes
CREATE TRIGGER create_post_trigger
    AFTER INSERT OR UPDATE ON reflections
    FOR EACH ROW
    EXECUTE FUNCTION create_post_from_reflection();

-- Trigger to update user last active timestamp
CREATE TRIGGER update_user_activity_on_annotation
    AFTER INSERT OR UPDATE ON annotations
    FOR EACH ROW
    EXECUTE FUNCTION update_user_last_active();

CREATE TRIGGER update_user_activity_on_reflection
    AFTER INSERT OR UPDATE ON reflections
    FOR EACH ROW
    EXECUTE FUNCTION update_user_last_active();

CREATE TRIGGER update_user_activity_on_like
    AFTER INSERT ON likes
    FOR EACH ROW
    EXECUTE FUNCTION update_user_last_active();

CREATE TRIGGER update_user_activity_on_comment
    AFTER INSERT ON comments
    FOR EACH ROW
    EXECUTE FUNCTION update_user_last_active();

-- Trigger to validate annotation privacy
CREATE TRIGGER validate_annotation_privacy_trigger
    BEFORE INSERT OR UPDATE ON annotations
    FOR EACH ROW
    EXECUTE FUNCTION validate_annotation_privacy();