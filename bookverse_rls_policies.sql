-- BookVerse Row Level Security (RLS) Policies
-- Privacy-first database security implementation

-- Enable RLS on all tables that contain user data
ALTER TABLE users ENABLE ROW LEVEL SECURITY;
ALTER TABLE books ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_books ENABLE ROW LEVEL SECURITY;
ALTER TABLE annotations ENABLE ROW LEVEL SECURITY;
ALTER TABLE reflections ENABLE ROW LEVEL SECURITY;
ALTER TABLE posts ENABLE ROW LEVEL SECURITY;
ALTER TABLE likes ENABLE ROW LEVEL SECURITY;
ALTER TABLE comments ENABLE ROW LEVEL SECURITY;
ALTER TABLE follows ENABLE ROW LEVEL SECURITY;
ALTER TABLE reports ENABLE ROW LEVEL SECURITY;
ALTER TABLE events ENABLE ROW LEVEL SECURITY;

-- Helper function to get current user ID from session
CREATE OR REPLACE FUNCTION get_current_user_id()
RETURNS UUID AS $$
BEGIN
  RETURN (SELECT id FROM users WHERE session_id = current_setting('app.current_session_id', true));
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Helper function to check if user follows another user
CREATE OR REPLACE FUNCTION is_following(follower_id UUID, following_id UUID)
RETURNS BOOLEAN AS $$
BEGIN
  RETURN EXISTS (
    SELECT 1 FROM follows 
    WHERE follows.follower_id = is_following.follower_id 
    AND follows.following_id = is_following.following_id
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Users table policies
-- Users can read their own profile and public profiles
CREATE POLICY users_select_policy ON users FOR SELECT
USING (
  id = get_current_user_id() OR -- own profile
  privacy_default = 'public' OR -- public profiles
  id IN ( -- profiles of users they follow
    SELECT following_id FROM follows 
    WHERE follower_id = get_current_user_id()
  )
);

-- Users can only update their own profile
CREATE POLICY users_update_policy ON users FOR UPDATE
USING (id = get_current_user_id())
WITH CHECK (id = get_current_user_id());

-- Users can insert their own profile
CREATE POLICY users_insert_policy ON users FOR INSERT
WITH CHECK (id = get_current_user_id() OR get_current_user_id() IS NULL);

-- Books table policies (books are generally public for discovery)
CREATE POLICY books_select_policy ON books FOR SELECT
USING (true); -- all books are discoverable

CREATE POLICY books_insert_policy ON books FOR INSERT
WITH CHECK (created_by = get_current_user_id() OR created_by IS NULL);

CREATE POLICY books_update_policy ON books FOR UPDATE
USING (created_by = get_current_user_id())
WITH CHECK (created_by = get_current_user_id());

-- User_books table policies (personal libraries)
CREATE POLICY user_books_select_policy ON user_books FOR SELECT
USING (user_id = get_current_user_id());

CREATE POLICY user_books_insert_policy ON user_books FOR INSERT
WITH CHECK (user_id = get_current_user_id());

CREATE POLICY user_books_update_policy ON user_books FOR UPDATE
USING (user_id = get_current_user_id())
WITH CHECK (user_id = get_current_user_id());

CREATE POLICY user_books_delete_policy ON user_books FOR DELETE
USING (user_id = get_current_user_id());

-- Annotations table policies (privacy-aware)
CREATE POLICY annotations_select_policy ON annotations FOR SELECT
USING (
  -- Get user_id from user_books table for ownership check
  EXISTS (
    SELECT 1 FROM user_books 
    WHERE user_books.id = annotations.user_book_id 
    AND user_books.user_id = get_current_user_id()
  ) OR
  -- Privacy-based access control
  CASE annotations.privacy_level
    WHEN 'public' THEN true
    WHEN 'friends' THEN EXISTS (
      SELECT 1 FROM user_books 
      JOIN follows ON follows.following_id = user_books.user_id
      WHERE user_books.id = annotations.user_book_id
      AND follows.follower_id = get_current_user_id()
    )
    ELSE false -- private annotations only visible to owner
  END
);

CREATE POLICY annotations_insert_policy ON annotations FOR INSERT
WITH CHECK (
  EXISTS (
    SELECT 1 FROM user_books 
    WHERE user_books.id = user_book_id 
    AND user_books.user_id = get_current_user_id()
  )
);

CREATE POLICY annotations_update_policy ON annotations FOR UPDATE
USING (
  EXISTS (
    SELECT 1 FROM user_books 
    WHERE user_books.id = annotations.user_book_id 
    AND user_books.user_id = get_current_user_id()
  )
)
WITH CHECK (
  EXISTS (
    SELECT 1 FROM user_books 
    WHERE user_books.id = annotations.user_book_id 
    AND user_books.user_id = get_current_user_id()
  )
);

CREATE POLICY annotations_delete_policy ON annotations FOR DELETE
USING (
  EXISTS (
    SELECT 1 FROM user_books 
    WHERE user_books.id = annotations.user_book_id 
    AND user_books.user_id = get_current_user_id()
  )
);

-- Reflections table policies (social sharing with privacy)
CREATE POLICY reflections_select_policy ON reflections FOR SELECT
USING (
  user_id = get_current_user_id() OR -- own reflections
  CASE privacy_level
    WHEN 'public' THEN true
    WHEN 'friends' THEN is_following(get_current_user_id(), user_id)
    ELSE false -- private reflections only to owner
  END
);

CREATE POLICY reflections_insert_policy ON reflections FOR INSERT
WITH CHECK (user_id = get_current_user_id());

CREATE POLICY reflections_update_policy ON reflections FOR UPDATE
USING (user_id = get_current_user_id())
WITH CHECK (user_id = get_current_user_id());

CREATE POLICY reflections_delete_policy ON reflections FOR DELETE
USING (user_id = get_current_user_id());

-- Posts table policies (only public and friends-only reflections become posts)
CREATE POLICY posts_select_policy ON posts FOR SELECT
USING (
  user_id = get_current_user_id() OR -- own posts
  EXISTS (
    SELECT 1 FROM reflections r
    WHERE r.id = reflection_id 
    AND (
      r.privacy_level = 'public' 
      OR (r.privacy_level = 'friends' AND is_following(get_current_user_id(), r.user_id))
    )
  )
);

CREATE POLICY posts_insert_policy ON posts FOR INSERT
WITH CHECK (user_id = get_current_user_id());

CREATE POLICY posts_update_policy ON posts FOR UPDATE
USING (user_id = get_current_user_id())
WITH CHECK (user_id = get_current_user_id());

CREATE POLICY posts_delete_policy ON posts FOR DELETE
USING (user_id = get_current_user_id());

-- Likes table policies
CREATE POLICY likes_select_policy ON likes FOR SELECT
USING (
  user_id = get_current_user_id() OR -- own likes
  EXISTS (
    SELECT 1 FROM posts p
    JOIN reflections r ON r.id = p.reflection_id
    WHERE p.id = post_id 
    AND (
      r.privacy_level = 'public' 
      OR (r.privacy_level = 'friends' AND is_following(get_current_user_id(), r.user_id))
      OR r.user_id = get_current_user_id()
    )
  )
);

CREATE POLICY likes_insert_policy ON likes FOR INSERT
WITH CHECK (user_id = get_current_user_id());

CREATE POLICY likes_delete_policy ON likes FOR DELETE
USING (user_id = get_current_user_id());

-- Comments table policies
CREATE POLICY comments_select_policy ON comments FOR SELECT
USING (
  user_id = get_current_user_id() OR -- own comments
  EXISTS (
    SELECT 1 FROM posts p
    JOIN reflections r ON r.id = p.reflection_id
    WHERE p.id = post_id 
    AND (
      r.privacy_level = 'public' 
      OR (r.privacy_level = 'friends' AND is_following(get_current_user_id(), r.user_id))
      OR r.user_id = get_current_user_id()
    )
  )
);

CREATE POLICY comments_insert_policy ON comments FOR INSERT
WITH CHECK (user_id = get_current_user_id());

CREATE POLICY comments_update_policy ON comments FOR UPDATE
USING (user_id = get_current_user_id())
WITH CHECK (user_id = get_current_user_id());

CREATE POLICY comments_delete_policy ON comments FOR DELETE
USING (user_id = get_current_user_id());

-- Follows table policies
CREATE POLICY follows_select_policy ON follows FOR SELECT
USING (
  follower_id = get_current_user_id() OR 
  following_id = get_current_user_id()
);

CREATE POLICY follows_insert_policy ON follows FOR INSERT
WITH CHECK (follower_id = get_current_user_id());

CREATE POLICY follows_delete_policy ON follows FOR DELETE
USING (follower_id = get_current_user_id());

-- Reports table policies (users can see their own reports)
CREATE POLICY reports_select_policy ON reports FOR SELECT
USING (reporter_id = get_current_user_id());

CREATE POLICY reports_insert_policy ON reports FOR INSERT
WITH CHECK (reporter_id = get_current_user_id());

-- Events table policies (users can only see their own events)
CREATE POLICY events_select_policy ON events FOR SELECT
USING (user_id = get_current_user_id());

CREATE POLICY events_insert_policy ON events FOR INSERT
WITH CHECK (user_id = get_current_user_id() OR user_id IS NULL);

-- Grant necessary permissions to authenticated users
GRANT USAGE ON SCHEMA public TO authenticated;
GRANT ALL ON ALL TABLES IN SCHEMA public TO authenticated;
GRANT ALL ON ALL SEQUENCES IN SCHEMA public TO authenticated;

-- Grant permissions for functions
GRANT EXECUTE ON FUNCTION get_current_user_id() TO authenticated;
GRANT EXECUTE ON FUNCTION is_following(UUID, UUID) TO authenticated;