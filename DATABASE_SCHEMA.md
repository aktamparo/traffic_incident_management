# Supabase Database Schema - Traffic Incident Management

**Project**: traffic_incident_management  
**Supabase URL**: https://wkfbcdpsbjblsflcvcks.supabase.co  
**Documentation Date**: April 17, 2026

---

## 1. INCIDENTS TABLE (Primary Table)

### Table Structure

| Column | Type | Constraints | Default | Notes |
|--------|------|-------------|---------|-------|
| `incident_id` | `bigint` | PRIMARY KEY, AUTO INCREMENT | - | Auto-generated unique identifier |
| `incident_type` | `incident_type_enum` | NOT NULL | - | Enum: Accident, Flooding, Road Closure, Construction, Breakdown, Stalled Vehicle |
| `incident_status` | `incident_status_enum` | NOT NULL | - | Enum: Reported, In Progress, Resolved, Cancelled |
| `description` | `text` | NULLABLE | NULL | Detailed description of the incident |
| `zone_id` | `integer` | FOREIGN KEY (zones.zone_id) | - | References the zones table |
| `reported_at` | `timestamp with time zone` | NOT NULL | NOW() | Auto-set when incident is created |
| `resolved_at` | `timestamp with time zone` | NULLABLE | NULL | Set when status changes to "Resolved" |
| `cancelled_at` | `timestamp with time zone` | NULLABLE | NULL | Set when status changes to "Cancelled" |
| `deleted_at` | `timestamp with time zone` | NULLABLE | NULL | Soft delete flag - NULL means active |

### Enums

#### `incident_status_enum`
- `Reported` - Initial status when incident is created
- `In Progress` - Status when incident is being handled
- `Resolved` - Final status when incident is resolved
- `Cancelled` - Final status when incident is cancelled

#### `incident_type_enum`
- `Accident`
- `Flooding`
- `Road Closure`
- `Construction`
- `Breakdown`
- `Stalled Vehicle`

### Key Relationships
- **Foreign Key**: `zone_id` → `zones.zone_id`
- **Soft Delete**: Incidents with non-NULL `deleted_at` are filtered out of queries
- **Real-time Subscriptions**: Table is monitored via PostgreSQL notifications for all changes

---

## 2. ZONES TABLE

### Table Structure

| Column | Type | Constraints | Notes |
|--------|------|-------------|-------|
| `zone_id` | `integer` | PRIMARY KEY | Unique identifier for zones/districts |
| `district_name` | `text` | - | Name of the district/zone |

### Usage
- Referenced in incidents table via foreign key
- Joined with incidents in queries to display district information
- Loaded separately in the app for dropdown selections

---

## 3. ACCOUNTS TABLE

### Table Structure

| Column | Type | Constraints | Notes |
|--------|------|-------------|-------|
| `auth_user_id` | `uuid` | PRIMARY KEY, FOREIGN KEY (auth.users.id) | Links to Supabase Auth user |
| `role` | `text` | NOT NULL | Currently set to 'ADMIN' - can be extended for other roles |

### Usage
- Created automatically on first login
- Used for role-based access control
- Currently only ADMIN users can access the system

---

## 4. AUTHENTICATION (Supabase Auth)

### Features Implemented
- **Email/Password Authentication**: Direct sign-in with email and password
- **Google OAuth**: Sign-in via Google accounts
- **User Metadata**: Stores additional user information
  - `display_name`: User's display name
  - `phone`: User's phone number
  - `name`: Name from OAuth provider

### Key Fields in `auth.users`
- `id`: UUID of the authenticated user
- `email`: User's email address
- `user_metadata`: JSON object containing custom fields
- `created_at`: Account creation timestamp

---

## 5. TIMESTAMP COLUMNS FOR AUDIT TRAIL

### Current Timestamp Implementation
The system uses three specific timestamp columns to track incident lifecycle:

1. **`reported_at`**
   - Set automatically when incident is created (PostgreSQL DEFAULT NOW())
   - Never changes after creation
   - Used to determine incident age and filter active incidents

2. **`resolved_at`**
   - NULL by default
   - Set to `DateTime.now().toIso8601String()` when status changes to "Resolved"
   - Set to NULL if status changes back from Resolved
   - Used to sort incident logs in reverse chronological order

3. **`cancelled_at`**
   - NULL by default
   - Set to `DateTime.now().toIso8601String()` when status changes to "Cancelled"
   - Set to NULL if status changes back from Cancelled
   - Allows tracking when incidents were cancelled vs resolved

4. **`deleted_at`** (Soft Delete)
   - NULL by default (incident is active)
   - Can be set to soft-delete incidents
   - All queries filter where `deleted_at IS NULL`

### Current Limitation
⚠️ **No dedicated status_history or audit trail table exists yet**

The current implementation:
- ✅ Tracks when incidents are reported, resolved, and cancelled
- ❌ Does NOT track intermediate status changes
- ❌ Does NOT track who made changes
- ❌ Does NOT audit field-level modifications (description, type, zone changes)

---

## 6. RPC (Remote Procedure Call) FUNCTIONS

### `get_enum_values(enum_name TEXT)`

**Purpose**: Retrieve all possible values for a given PostgreSQL enum type

**Parameters**:
- `enum_name`: Name of the enum type (e.g., 'incident_status_enum', 'incident_type_enum')

**Returns**: Array of objects with `enum_value` field

**Usage in Code**:
```dart
final statusResponse = await _supabase.rpc(
  'get_enum_values',
  params: {'enum_name': 'incident_status_enum'},
);
```

**Fallback**: If RPC fails, hardcoded values are used:
- Statuses: ['Reported', 'In Progress', 'Resolved', 'Cancelled']
- Types: ['Accident', 'Flooding', 'Road Closure', 'Construction', 'Breakdown', 'Stalled Vehicle']

---

## 7. QUERY PATTERNS IN USE

### Load Active Incidents (Reported, In Progress)
```dart
await _supabase
    .from('incidents')
    .select('*, zones(district_name)')
    .or('incident_status.eq.Reported,incident_status.eq.In Progress')
    .filter('deleted_at', 'is', null)
    .order('reported_at', ascending: false)
```

### Load Historical Incidents (Resolved, Cancelled)
```dart
await _supabase
    .from('incidents')
    .select('*, zones(district_name)')
    .or('incident_status.eq.Resolved,incident_status.eq.Cancelled')
    .filter('deleted_at', 'is', null)
    .order('resolved_at', ascending: false)
```

### Create New Incident
```dart
await _supabase.from('incidents').insert({
  'incident_type': type,
  'description': description,
  'zone_id': int.tryParse(zoneId) ?? 1,
  'incident_status': 'Reported',
  // reported_at is set by PostgreSQL DEFAULT NOW()
})
```

### Update Incident Status
```dart
await _supabase
    .from('incidents')
    .update({
      'incident_status': newStatus,
      'resolved_at': DateTime.now().toIso8601String(), // if Resolved
      'cancelled_at': DateTime.now().toIso8601String(), // if Cancelled
    })
    .eq('incident_id', incidentId)
```

---

## 8. REAL-TIME SUBSCRIPTIONS

### PostgreSQL Change Events
The app subscribes to all changes on the `incidents` table:

```dart
_incidentsSubscription = _supabase.channel('incidents_changes');

_incidentsSubscription!
    .onPostgresChanges(
      event: PostgresChangeEvent.all, // INSERT, UPDATE, DELETE
      schema: 'public',
      table: 'incidents',
      callback: (payload) async {
        await _loadIncidents();
        await _loadIncidentLog();
      },
    )
    .subscribe()
```

**Triggers**: Automatically reloads incidents when:
- New incident is created
- Incident status is updated
- Any field is modified
- Incident is deleted

---

## 9. SOFT DELETE STRATEGY

### Implementation
- Incidents are never physically deleted from the database
- `deleted_at` column is set to mark deletion
- All queries include: `.filter('deleted_at', 'is', null)`

### Benefits
- Historical data is preserved
- Accidental deletions can be recovered
- Provides audit trail of when incidents were deleted
- Complies with data retention policies

---

## 10. RECOMMENDATIONS FOR ENHANCEMENT

### 1. Status History Table (RECOMMENDED)
Create a dedicated audit table to track all status changes:

```sql
CREATE TABLE incident_status_history (
  history_id BIGSERIAL PRIMARY KEY,
  incident_id BIGINT REFERENCES incidents(incident_id),
  old_status incident_status_enum,
  new_status incident_status_enum,
  changed_by UUID REFERENCES auth.users(id),
  changed_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  change_reason TEXT,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);
```

### 2. Full Audit Trail Table
Track all changes to any incident field:

```sql
CREATE TABLE incident_audit_log (
  audit_id BIGSERIAL PRIMARY KEY,
  incident_id BIGINT REFERENCES incidents(incident_id),
  changed_by UUID REFERENCES auth.users(id),
  field_name TEXT,
  old_value TEXT,
  new_value TEXT,
  changed_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  change_type VARCHAR(10) -- INSERT, UPDATE, DELETE
);
```

### 3. Add User Tracking
Add `created_by` and `updated_by` columns to incidents table:

```sql
ALTER TABLE incidents ADD COLUMN created_by UUID REFERENCES auth.users(id);
ALTER TABLE incidents ADD COLUMN updated_by UUID REFERENCES auth.users(id);
ALTER TABLE incidents ADD COLUMN updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW();
```

### 4. PostgreSQL Trigger for Updated_At
Automatically update `updated_at` on any modification:

```sql
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ language 'plpgsql';

CREATE TRIGGER update_incidents_updated_at BEFORE UPDATE ON incidents
  FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
```

### 5. Better Error Handling in RPC
Add proper SQL function for enum values with error handling

### 6. Indexing Strategy
Create indexes on frequently queried columns:
- `incident_status` (for filtering active vs historical)
- `zone_id` (for joins with zones table)
- `reported_at` (for sorting and date filtering)
- `deleted_at` (for soft delete filtering)

---

## 11. FILES REFERENCING DATABASE SCHEMA

| File | Database Operations |
|------|---------------------|
| [lib/screens/dashboard_screen.dart](lib/screens/dashboard_screen.dart#L101) | Load incidents, zones, enums; create incidents; real-time subscriptions |
| [lib/screens/incident_details_screen.dart](lib/screens/incident_details_screen.dart#L51) | Load incident details; update incident status; fetch enums |
| [lib/screens/login_screen.dart](lib/screens/login_screen.dart#L32) | Query and manage accounts table; role-based access control |
| [lib/screens/my_account_screen.dart](lib/screens/my_account_screen.dart#L46) | User profile management via auth metadata |

---

## Summary

### Current Schema Status
✅ **incidents** table - Fully functional with enum support  
✅ **zones** table - Integrated for geographic filtering  
✅ **accounts** table - Linked to Supabase Auth  
✅ **Timestamp tracking** - reported_at, resolved_at, cancelled_at, deleted_at  
✅ **Soft delete** - Implemented via deleted_at column  
✅ **Real-time sync** - PostgreSQL notifications working  
✅ **RPC functions** - get_enum_values available  

❌ **Status history table** - Not implemented  
❌ **Full audit trail** - Not implemented  
❌ **User tracking** - created_by/updated_by not in place  
❌ **Indexes** - Unclear if optimal indexes exist  

### Access Pattern
- Active incidents (Reported, In Progress) displayed on dashboard
- Historical incidents (Resolved, Cancelled) shown in incident log
- Both views filtered to exclude soft-deleted incidents
- Data automatically syncs in real-time when changes occur
