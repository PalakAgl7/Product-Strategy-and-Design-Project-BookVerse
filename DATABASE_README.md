# BookVerse Database Documentation

This directory contains all the SQL files and database code for the BookVerse social reading platform. The database is built on PostgreSQL with Supabase, utilizing Row Level Security (RLS) for privacy-first design.

## File Overview

### Core Database Files

1. **`bookverse_schema.sql`** - Complete database schema
   - All table definitions with proper constraints
   - Indexes for optimal performance
   - Foreign key relationships
   - Full-text search setup

2. **`bookverse_rls_policies.sql`** - Row Level Security policies
   - Privacy-first security implementation
   - Granular access control for all user data
   - Helper functions for permission checking
   - Deny-by-default security model

3. **`bookverse_functions_triggers.sql`** - Database business logic
   - Automated counting and updates
   - Data validation triggers
   - Complex query functions (feed generation, search, statistics)
   - Maintenance and cleanup functions

4. **`bookverse_api_queries.sql`** - Application layer queries
   - CRUD operations for all entities
   - Social interaction queries
   - Search and discovery functionality
   - Analytics and reporting queries

5. **`bookverse_setup.sql`** - Complete database initialization
   - All-in-one setup script
   - Extension installation
   - Initial configuration and seed data
   - Performance optimization

6. **`bookverse_sample_data.sql`** - Test data and examples
   - Sample users, books, annotations, and social interactions
   - Test queries for validation
   - Performance testing examples
   - Data integrity checks

## Database Architecture

### Core Entities

- **Users**: Session-based authentication with privacy controls
- **Books**: Book catalog with metadata and genre tagging
- **User_Books**: Personal libraries with reading status tracking
- **Annotations**: Text highlights with comments and privacy levels
- **Reflections**: Social posts created from annotations
- **Posts**: Public/friends-only social feed items
- **Likes/Comments**: Social engagement features
- **Follows**: User relationship management

### Key Features

- **Privacy-First Design**: Granular privacy controls at annotation and reflection levels
- **Real-Time Social**: Live updates for likes, comments, and feed changes
- **Full-Text Search**: PostgreSQL text search across books, annotations, and reflections
- **Performance Optimized**: Comprehensive indexing strategy for mobile-first usage
- **Data Integrity**: Constraints, triggers, and validation functions

## Setup Instructions

### Quick Setup (Supabase)

1. Create a new Supabase project
2. Run the setup script:
   ```sql
   -- Execute in Supabase SQL editor
   \i bookverse_setup.sql
   ```
3. Apply RLS policies:
   ```sql
   \i bookverse_rls_policies.sql
   ```
4. Add functions and triggers:
   ```sql
   \i bookverse_functions_triggers.sql
   ```
5. (Optional) Load sample data:
   ```sql
   \i bookverse_sample_data.sql
   ```

### Manual Setup (PostgreSQL)

1. Create database:
   ```bash
   createdb bookverse
   ```
2. Execute scripts in order:
   ```bash
   psql bookverse -f bookverse_setup.sql
   psql bookverse -f bookverse_rls_policies.sql
   psql bookverse -f bookverse_functions_triggers.sql
   psql bookverse -f bookverse_sample_data.sql
   ```

## Key Database Functions

### User Management
- `get_current_user_id()` - Get user ID from session
- `get_user_reading_stats(user_uuid)` - Complete user statistics
- Session-based authentication for MVP

### Social Features
- `get_user_feed(user_uuid, limit, offset)` - Privacy-aware social feed
- `is_following(follower_id, following_id)` - Relationship checking
- Real-time engagement counting via triggers

### Search & Discovery
- `search_content(query, user_uuid, limit)` - Full-text search with privacy
- Similarity search with trigram indexes
- Trending content based on recent engagement

### Data Maintenance
- `cleanup_orphaned_posts()` - Remove orphaned social content
- `maintain_database()` - Comprehensive maintenance routine
- Automatic timestamp updates via triggers

## Security Model

### Row Level Security (RLS)
- **Deny by default** - All tables protected
- **Privacy-aware access** - Respects user privacy settings
- **Relationship-based permissions** - Friends can see friends-only content
- **Ownership verification** - Users can only modify their own data

### Privacy Levels
- **Private**: Only visible to owner
- **Friends**: Visible to followers only
- **Public**: Visible to all users

### Session Management
- Session-based authentication for MVP simplicity
- Device fingerprinting for security
- Automatic session expiration (30 days default)

## Performance Considerations

### Indexing Strategy
- **Composite indexes** for common query patterns
- **Full-text indexes** for search functionality
- **Partial indexes** for filtered queries
- **Trigram indexes** for similarity search

### Query Optimization
- **Prepared statements** in API queries file
- **Pagination support** for large result sets
- **Efficient joins** using proper foreign keys
- **Materialized statistics** via functions

### Scaling Considerations
- **Partitioning ready** - Events table can be partitioned by date
- **Read replicas** - All read queries marked for replication
- **Connection pooling** - Designed for PgBouncer compatibility
- **Caching friendly** - Statistics functions cacheable

## Development Workflow

### Making Schema Changes
1. Create migration file following pattern: `YYYYMMDD_migration_name.sql`
2. Test migration on sample data
3. Update RLS policies if needed
4. Add new API queries to `bookverse_api_queries.sql`
5. Update sample data for testing

### Testing Database Changes
1. Load sample data: `\i bookverse_sample_data.sql`
2. Run test queries from sample data file
3. Check performance with `EXPLAIN ANALYZE`
4. Validate data integrity with included checks
5. Test RLS policies with different user sessions

## Monitoring & Maintenance

### Regular Maintenance Tasks
- Run `maintain_database()` function weekly
- Monitor query performance via `pg_stat_statements`
- Check RLS policy effectiveness with access logs
- Validate data integrity with included queries

### Performance Monitoring
- Track slow queries (>500ms)
- Monitor index usage efficiency
- Watch connection pool utilization
- Alert on security policy violations

## API Integration

### Session Management
Set session context before queries:
```sql
SET app.current_session_id = 'user_session_token';
```

### Error Handling
All RLS policies return empty results (not errors) for unauthorized access, maintaining privacy while preventing information leakage.

### Batch Operations
Use transactions for multi-step operations:
```sql
BEGIN;
-- Multiple related operations
COMMIT;
```

## Troubleshooting

### Common Issues
1. **RLS Policy Denials**: Check session context setting
2. **Performance Issues**: Run `ANALYZE` on affected tables
3. **Search Not Working**: Verify full-text indexes created
4. **Trigger Failures**: Check constraint violations

### Debug Queries
- Check user permissions: Select from tables with different session contexts
- Validate RLS: Use `EXPLAIN` with RLS policies
- Monitor performance: Use `pg_stat_user_tables` for table statistics
- Check constraints: Run validation queries from sample data file

## Security Best Practices

1. **Never disable RLS** - All user data tables must have RLS enabled
2. **Validate session context** - Always set session ID before queries
3. **Use prepared statements** - Prevent SQL injection
4. **Audit access patterns** - Monitor for unusual query patterns
5. **Regular security reviews** - Check RLS policies match business logic

## Future Enhancements

### Planned Features
- **Read receipts** - Track when users read annotations
- **Book clubs** - Group management and shared reading
- **Recommendation engine** - ML-based book suggestions
- **Advanced analytics** - Reading pattern analysis

### Scaling Improvements
- **Database sharding** - Partition by user or geographic region
- **Read replicas** - Separate read/write workloads
- **Caching layer** - Redis for frequently accessed data
- **Search service** - Dedicated search infrastructure (Elasticsearch)

This database architecture provides a solid foundation for the BookVerse MVP while being designed for future scale and feature expansion.