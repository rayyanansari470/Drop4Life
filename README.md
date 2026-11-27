# Drop4Life FYP - React Native + Supabase

## Project Structure

```
drop4life/
├── native/                  # React Native project
│   ├── src/
│   │   └── supabase-config.ts    # Supabase URL and anon key
│   ├── package.json
│   └── ...
├── supabase/                # Supabase CLI migrations and config
│   ├── config.toml
│   ├── 20261125000001_donor_recipient_profiles.sql
│   ├── 20261125000002_compatible_donors_invitations.sql
│   ├── 20261125000003_contact_sharing_donation_confirmation.sql
│   └── 20261125000004_rewards_leaderboard_functions.sql
└── README.md
```

## Setup Instructions

### 1. Install Node.js and React Native CLI

You'll need Node.js installed. Download from: https://nodejs.org/

Then install the React Native CLI:

```bash
npm install -g react-native@latest
```

### 2. Install Project Dependencies

```bash
cd native
npm install
```

### 3. Configure Supabase

Edit `native/src/supabase-config.ts` with your Supabase project credentials:

```typescript
export const SUPABASE_URL = 'https://your-project-ref.supabase.co';
export const SUPABASE_ANON_KEY = 'your-anon-publishable-key';
```

**Important:** Leave your hosted Supabase project untouched. The migrations will be run via the Supabase CLI against your project.

### 4. Initialize Supabase CLI (run in project root)

```bash
# Install Supabase CLI
npm install -g supabase

# Login to Supabase
supabase login

# Link your project
supabase link --project-ref YOUR_SUPABASE_PROJECT_REF

# Or if you already have a project, just configure the URL and key
# in native/src/supabase-config.ts and run:
supabase init
```

### 5. Run Supabase Migrations

```bash
# Apply all migrations to your local/remote database
supabase db push

# Or apply migrations individually:
supabase db execute --file supabase/20261125000001_donor_recipient_profiles.sql
supabase db execute --file supabase/20261125000002_compatible_donors_invitations.sql
supabase db execute --file supabase/20261125000003_contact_sharing_donation_confirmation.sql
supabase db execute --file supabase/20261125000004_rewards_leaderboard_functions.sql
```

### 6. Enable Row-Level Security

After running migrations, enable RLS on the tables:

```bash
supabase db reset  # Or run ALTER TABLE statements manually
```

RLS policies are defined in the migration files. Ensure the following are enabled:
- `alter table donor_profiles enable row level security;`
- `alter table recipient_profiles enable row level security;`
- `alter table invitations enable row level security;`
- `alter table donation_confirmations enable row level security;`
- `alter table contact_shares enable row level security;`

### 7. Connect Supabase to the React Native App

In `native/src/supabase-config.ts`, add your Supabase config:

```typescript
import { createClient } from '@supabase/supabase-js';
import { SUPABASE_URL, SUPABASE_ANON_KEY } from './supabase-config';

export const supabase = createClient(SUPABASE_URL, SUPABASE_ANON_KEY);
```

### 8. Add Supabase JavaScript SDK to package.json

Add to `native/package.json` dependencies:

```json
{
  "dependencies": {
    "react": "18.3.0",
    "react-native": "0.74.2",
    "@supabase/supabase-js": "^2.39.0"
  }
}
```

Then run: `npm install @supabase/supabase-js`

### 9. Launch Android

```bash
# Start the Metro development server
npx react-native start

# In a separate terminal, launch Android
npx react-native run-android
```

### 10. Signup/Sign-in Flow

The app uses Supabase Auth with email/password:

- **Signup**: `supabase.auth.signUp({ email, password })`
- **Signin**: `supabase.auth.signInWithPassword({ email, password })`
- **Session persistence**: Supabase automatically persists sessions via `localStorage`
- **Signout**: `supabase.auth.signOut()`

### 11. Tagline

"Every Drop Counts, Every Life Matters."

## Migration Summary

1. **01_donor_recipient_profiles.sql**: Donor and recipient profiles with location, blood group, availability, and RLS
2. **02_compatible_donors_invitations.sql**: Compatible donors view within 3 km, invitations table, contact sharing tracking
3. **03_contact_sharing_donation_confirmation.sql**: Contact shares table, donation confirmations with reward points
3. **04_rewards_leaderboard_functions.sql**: Server-side matching functions, triggers, rewards leaderboard view

## Critical Notes

- Row-level security (RLS) policies are embedded in the migration files
- Server-side matching via `find_compatible_donors()` function ensures only compatible, available donors are returned
- Contact sharing is gated by explicit user consent (`contact_shares` table)
- Reward points: 10 points per confirmed donation, +5 bonus if contact was shared
- The `award_donation_rewards()` function handles server-side points awarding
- All location data is private; only lat/lng stored, no constant tracking