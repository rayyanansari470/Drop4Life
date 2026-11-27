-- Migration: 20261125000002_compatible_donors_invitations.sql
-- Available compatible donors within 3 km, invitation acceptance, contact sharing

-- Enable pgvector for distance calculations (if not already enabled)
CREATE EXTENSION IF NOT EXISTS "pgvector";

-- Invitations table - tracks donor invitations to requests
CREATE TABLE IF NOT EXISTS invitations (
  id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
  request_id UUID REFERENCES recipient_profiles(id) ON DELETE CASCADE,
  donor_id UUID REFERENCES donor_profiles(id) ON DELETE CASCADE,
  status TEXT DEFAULT 'pending' CHECK (status IN ('pending', 'accepted', 'declined')),
  contact_shared BOOLEAN DEFAULT false,
  created_at TIMESTAMPTZ DEFAULT now(),
  responded_at TIMESTAMPTZ
);

-- Indexes for invitation lookups
CREATE INDEX IF NOT EXISTS idx_invitations_request_id ON invitations (request_id);
CREATE INDEX IF NOT EXISTS idx_invitations_donor_id ON invitations (donor_id);
CREATE INDEX IF NOT EXISTS idx_invitations_status ON invitations (status);

-- Compatible donors view within 3 km
-- This view finds donors matching the recipient's blood group within 3 km
CREATE OR REPLACE VIEW compatible_donors_within_3km AS
SELECT
  dp.id,
  dp.full_name,
  dp.blood_group,
  dp.phone,
  dp.location_lat,
  dp.location_lng,
  dp.is_available,
  -- Distance calculation using Haversine formula with Earth radius in km
  (6371 * acos(
    cos(radians(dp.location_lat)) * cos(radians(rp.location_lat)) *
    cos(radians(dp.location_lng) - radians(rp.location_lng)) +
    sin(radians(dp.location_lat)) * sin(radians(rp.location_lat))
  )) AS distance_km
FROM donor_profiles dp
JOIN recipient_profiles rp ON dp.blood_group = rp.blood_group
WHERE dp.is_available = true
  AND dp.location_lat IS NOT NULL
  AND dp.location_lng IS NOT NULL
  AND (6371 * acos(
    cos(radians(dp.location_lat)) * cos(radians(rp.location_lat)) *
    cos(radians(dp.location_lng) - radians(rp.location_lng)) +
    sin(radians(dp.location_lat)) * sin(radians(rp.location_lat))
  )) <= 3;

-- Acceptance tracking for donations
CREATE TABLE IF NOT EXISTS donation_confirmations (
  id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
  request_id UUID REFERENCES recipient_profiles(id) ON DELETE CASCADE,
  donor_id UUID REFERENCES donor_profiles(id) ON DELETE CASCADE,
  confirmed_at TIMESTAMPTZ DEFAULT now(),
  donation_completed BOOLEAN DEFAULT false,
  reward_points INTEGER DEFAULT 10
);

-- Indexes for donation confirmations
CREATE INDEX IF NOT EXISTS idx_donation_confirmations_request_id ON donation_confirmations (request_id);
CREATE INDEX IF NOT EXISTS idx_donation_confirmations_donor_id ON donation_confirmations (donor_id);

-- Row-level security policies
-- Allow users to manage their own profiles
CREATE POLICY "Users can insert own donor profile" ON donor_profiles
  FOR INSERT WITH CHECK (auth.uid() = id);

CREATE POLICY "Users can view own donor profile" ON donor_profiles
  FOR SELECT USING (auth.uid() = id);

CREATE POLICY "Users can update own donor profile" ON donor_profiles
  FOR UPDATE USING (auth.uid() = id);

CREATE POLICY "Users can insert own recipient profile" ON recipient_profiles
  FOR INSERT WITH CHECK (auth.uid() = id);

CREATE POLICY "Users can view own recipient profile" ON recipient_profiles
  FOR SELECT USING (auth.uid() = id);

CREATE POLICY "Users can update own recipient profile" ON recipient_profiles
  FOR UPDATE USING (auth.uid() = id);

-- Invitation RLS policies
CREATE POLICY "Users can create invitations for own requests" ON invitations
  FOR INSERT WITH CHECK (
    EXISTS (SELECT 1 FROM recipient_profiles WHERE id = recipient_id AND auth.uid() = id)
  );

CREATE POLICY " donors can view own invitations" ON invitations
  FOR SELECT USING (auth.uid() = donor_id);

CREATE POLICY "Recipients can view own invitations" ON invitations
  FOR SELECT USING (auth.uid() = recipient_id);

CREATE POLICY "Users can update own invitation status" ON invitations
  FOR UPDATE USING (auth.uid() = donor_id OR auth.uid() = recipient_id);

-- Donation confirmation RLS policies
CREATE POLICY "Users can insert own donation confirmation" ON donation_confirmations
  FOR INSERT WITH CHECK (auth.uid() = donor_id);

CREATE POLICY "Users can view own donation confirmations" ON donation_confirmations
  FOR SELECT USING (auth.uid() = donor_id OR auth.uid() = (SELECT id FROM recipient_profiles WHERE id = request_id));

-- Rewards leaderboard view
CREATE OR REPLACE VIEW rewards_leaderboard AS
SELECT
  dp.id,
  dp.full_name,
  dp.blood_group,
  COALESCE(dc.total_donations, 0) AS total_donations,
  COALESCE(SUM(dc2.reward_points), 0) AS total_reward_points,
  COUNT(DISTINCT dc.id) AS donation_count
FROM donor_profiles dp
LEFT JOIN donation_confirmations dc ON dp.id = dc.donor_id
LEFT JOIN donation_confirmations dc2 ON dp.id = dc2.donor_id
GROUP BY dp.id, dp.full_name, dp.blood_group, dp.total_donations
ORDER BY total_reward_points DESC, total_donations DESC;