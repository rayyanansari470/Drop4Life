-- Migration: 20261125000003_contact_sharing_donation_confirmation.sql
-- Contact sharing after invitation acceptance, donation confirmation, rewards leaderboard

-- Update the invitations table to handle contact sharing
-- (Migration 2 already created the invitations table, adding any missing columns)

-- Add contact sharing tracking column if not exists (using ALTER ADD COLUMN pattern)
-- Note: In Supabase, we'll handle this via the existing schema

-- Donation confirmations with contact sharing
CREATE TABLE IF NOT EXISTS contact_shares (
  id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
  invitation_id UUID REFERENCES invitations(id) ON DELETE CASCADE,
  donor_id UUID REFERENCES donor_profiles(id) ON DELETE CASCADE,
  recipient_id UUID REFERENCES recipient_profiles(id) ON DELETE CASCADE,
  phone_shared BOOLEAN DEFAULT false,
  location_shared BOOLEAN DEFAULT false,
  shared_at TIMESTAMPTZ DEFAULT now(),
  consent_revoked BOOLEAN DEFAULT false,
  created_at TIMESTAMPTZ DEFAULT now()
);

-- Indexes for contact shares
CREATE INDEX IF NOT EXISTS idx_contact_shares_invitation_id ON contact_shares (invitation_id);
CREATE INDEX IF NOT EXISTS idx_contact_shares_donor_id ON contact_shares (donor_id);
CREATE INDEX IF NOT EXISTS idx_contact_shares_recipient_id ON contact_shares (recipient_id);

-- Revoke consent policy tracking - update invitations table
-- Add a flag to track if contact has been shared after acceptance
ALTER TABLE invitations ADD COLUMN IF NOT EXISTS contact_shared_at TIMESTAMPTZ;

-- Update donation confirmations to include contact share reference
ALTER TABLE donation_confirmations ADD COLUMN IF NOT EXISTS contact_share_id UUID REFERENCES contact_shares(id) ON DELETE SET NULL;

-- Row-level security for contact_shares
CREATE POLICY "Users can view own contact shares" ON contact_shares
  FOR SELECT USING (
    auth.uid() = donor_id OR auth.uid() = recipient_id
  );

CREATE POLICY "Users can update own contact share consent" ON contact_shares
  FOR UPDATE USING (
    auth.uid() = donor_id OR auth.uid() = recipient_id
  );

-- Updated donation confirmation RLS to include contact share
DROP POLICY IF EXISTS "Users can view own donation confirmations" ON donation_confirmations;
CREATE POLICY "Users can view own donation confirmations with contact" ON donation_confirmations
  FOR SELECT USING (
    auth.uid() = donor_id OR auth.uid() = (SELECT id FROM recipient_profiles WHERE id = request_id)
  );

-- Updated rewards leaderboard with contact sharing stats
CREATE OR REPLACE VIEW rewards_leaderboard_v2 AS
SELECT
  dp.id,
  dp.full_name,
  dp.blood_group,
  COALESCE(dc.total_donations, 0) AS total_donations,
  COALESCE(SUM(dc.reward_points + CASE WHEN cs.id IS NOT NULL THEN 5 ELSE 0 END), 0) AS total_reward_points,
  COUNT(DISTINCT dc.id) AS donation_count,
  COUNT(DISTINCT cs.id) AS contacts_shared
FROM donor_profiles dp
LEFT JOIN donation_confirmations dc ON dp.id = dc.donor_id
LEFT JOIN contact_shares cs ON dc.id = cs.invitation_id
GROUP BY dp.id, dp.full_name, dp.blood_group, dp.total_donations
ORDER BY total_reward_points DESC, total_donations DESC;