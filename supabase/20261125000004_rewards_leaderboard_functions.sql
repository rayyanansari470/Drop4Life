-- Migration: 20261125000004_rewards_leaderboard_functions.sql
-- Server-side matching function, triggers, and final setup

-- Function to find compatible donors within 3 km for a given recipient
CREATE OR REPLACE FUNCTION find_compatible_donors(
  p_recipient_id UUID
)
RETURNS TABLE (
  donor_id UUID,
  donor_name TEXT,
  donor_blood_group TEXT,
  distance_km DOUBLE PRECISION,
  phone TEXT
)
LANGUAGE plpgsql
STABLE
AS $$
BEGIN
  RETURN QUERY
  SELECT
    dp.id AS donor_id,
    dp.full_name AS donor_name,
    dp.blood_group AS donor_blood_group,
    (6371 * acos(
      cos(radians(dp.location_lat)) * cos(radians(rp.location_lat)) *
      cos(radians(dp.location_lng) - radians(rp.location_lng)) +
      sin(radians(dp.location_lat)) * sin(radians(rp.location_lat))
    )) AS distance_km,
    dp.phone AS phone
  FROM donor_profiles dp
  JOIN recipient_profiles rp ON dp.blood_group = rp.blood_group AND dp.id != rp.id
  WHERE dp.is_available = true
    AND dp.location_lat IS NOT NULL
    AND dp.location_lng IS NOT NULL
    AND (6371 * acos(
      cos(radians(dp.location_lat)) * cos(radians(rp.location_lat)) *
      cos(radians(dp.location_lng) - radians(rp.location_lng)) +
      sin(radians(dp.location_lat)) * sin(radians(rp.location_lat))
    )) <= 3
    AND dp.id NOT IN (
      SELECT donor_id FROM invitations WHERE request_id = p_recipient_id AND status = 'accepted'
    )
  ORDER BY distance_km;
END;
$$;

-- Function to check if a donor-invitation pair has contact sharing consent
CREATE OR REPLACE FUNCTION has_contact_sharing_consent(
  p_donor_id UUID,
  p_recipient_id UUID
)
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
AS $$
BEGIN
  RETURN EXISTS (
    SELECT 1 FROM invitations i
    JOIN contact_shares cs ON i.id = cs.invitation_id
    WHERE i.donor_id = p_donor_id
      AND i.recipient_id = p_recipient_id
      AND cs.phone_shared = true
  );
END;
$$;

-- Function to award rewards points for donation confirmation
CREATE OR REPLACE FUNCTION award_donation_rewards(
  p_donor_id UUID,
  p_request_id UUID
)
RETURNS INTEGER
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
  points INTEGER;
BEGIN
  -- Award 10 points for confirmation, bonus 5 if contact was shared
  UPDATE donation_confirmations
  SET reward_points = 10 + CASE WHEN contact_share_id IS NOT NULL THEN 5 ELSE 0 END,
      confirmed_at = now()
  WHERE donor_id = p_donor_id
    AND request_id = p_request_id
    AND confirmed_at IS NULL;

  SELECT reward_points INTO points
  FROM donation_confirmations
  WHERE donor_id = p_donor_id
    AND request_id = p_request_id
    AND confirmed_at IS NOT NULL
  ORDER BY confirmed_at DESC
  LIMIT 1;

  RETURN COALESCE(points, 0);
END;
$$;

-- Trigger to update recipient_profiles.updated_at
CREATE OR REPLACE FUNCTION handle_recipient_profiles_updated_at()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER IF NOT EXISTS trigger_recipient_profiles_updated_at
  BEFORE UPDATE ON recipient_profiles
  FOR EACH ROW
  EXECUTE FUNCTION handle_recipient_profiles_updated_at();

-- Grant public usage of functions (for authenticated routes)
GRANT EXECUTE ON find_compatible_donors TO public;
GRANT EXECUTE ON has_contact_sharing_consent TO public;
GRANT EXECUTE ON award_donation_rewards TO public;

-- Comment documentation
COMMENT ON TABLE donor_profiles IS 'Profile of eligible blood donors with location and availability';
COMMENT ON TABLE recipient_profiles IS 'Profile of patients/requesters needing blood';
COMMENT ON TABLE invitations IS 'Invitations sent from recipients to available matching donors';
COMMENT ON TABLE donation_confirmations IS 'Confirmed donations with reward points';
COMMENT ON TABLE contact_shares IS 'Track consented contact information sharing';
COMMENT ON VIEW compatible_donors_within_3km IS 'View of compatible donors within 3 km radius of a recipient blood group';
COMMENT ON VIEW rewards_leaderboard_v2 IS 'Ranked leaderboard of donors by reward points and donation count';
COMMENT ON FUNCTION find_compatible_donors(uuid) IS 'Find compatible donors within 3 km for a recipient, excluding already-accepted invitations';
COMMENT ON FUNCTION has_contact_sharing_consent(uuid, uuid) IS 'Check if donor and recipient have consented to contact sharing';
COMMENT ON FUNCTION award_donation_rewards(uuid, uuid) IS 'Award reward points for donation confirmation, bonus if contact was shared';