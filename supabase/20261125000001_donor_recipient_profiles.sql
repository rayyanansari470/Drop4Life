-- Migration: 20261125000001_donor_recipient_profiles.sql
-- Donor and recipient profiles with row-level security

-- Enable UUID extension
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- Donor profiles table
CREATE TABLE IF NOT EXISTS donor_profiles (
  id UUID REFERENCES auth.users(id) ON DELETE CASCADE PRIMARY KEY,
  full_name TEXT NOT NULL,
  blood_group TEXT NOT NULL,
  phone TEXT NOT NULL,
  location_lat DOUBLE PRECISION,
  location_lng DOUBLE PRECISION,
  last_location_update TIMESTAMPTZ DEFAULT now(),
  is_available BOOLEAN DEFAULT true,
  last_donation_date TIMESTAMPTZ,
  total_donations INTEGER DEFAULT 0,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

-- Recipient profiles table
CREATE TABLE IF NOT EXISTS recipient_profiles (
  id UUID REFERENCES auth.users(id) ON DELETE CASCADE PRIMARY KEY,
  full_name TEXT NOT NULL,
  blood_group TEXT NOT NULL,
  phone TEXT,
  address TEXT,
  hospital_name TEXT,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

-- Indexes for location-based queries
CREATE INDEX IF NOT EXISTS idx_donor_profiles_location ON donor_profiles (location_lat, location_lng);
CREATE INDEX IF NOT EXISTS idx_donor_profiles_blood_group ON donor_profiles (blood_group);
CREATE INDEX IF NOT EXISTS idx_donor_profiles_available ON donor_profiles (is_available);

-- Update triggers
CREATE OR REPLACE FUNCTION handle_donor_profiles_updated_at()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER IF NOT EXISTS trigger_donor_profiles_updated_at
  BEFORE UPDATE ON donor_profiles
  FOR EACH ROW
  EXECUTE FUNCTION handle_donor_profiles_updated_at();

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