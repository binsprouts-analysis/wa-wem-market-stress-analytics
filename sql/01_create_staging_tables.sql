-- ============================================================
-- P01 — 01_create_staging_tables.sql
-- Purpose:
-- Create the PostgreSQL schemas and canonical staging tables
-- used by the 2025 WA WEM MVP.
--
-- Run this script against a fresh P01 database before loading
-- source data. Tables intentionally use primary keys to prevent
-- duplicate natural-key records during ingestion.
-- ============================================================

CREATE SCHEMA IF NOT EXISTS staging;
CREATE SCHEMA IF NOT EXISTS analytics;


-- ============================================================
-- Operational demand
-- Grain: one row per 5-minute dispatch interval
-- Key: dispatch_interval
-- ============================================================

CREATE TABLE staging.operational_demand (
    dispatch_interval TIMESTAMP PRIMARY KEY,
    operational_demand NUMERIC,
    unscheduled_operational_demand NUMERIC,
    operational_withdrawal NUMERIC,
    source_file TEXT,
    extracted_at TIMESTAMP NULL,
    loaded_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);


-- ============================================================
-- Market clearing price
-- Grain: one row per 5-minute dispatch interval
-- Key: dispatch_interval
-- ============================================================

CREATE TABLE staging.market_clearing_price (
    dispatch_interval TIMESTAMP PRIMARY KEY,
    energy_clearing_price NUMERIC,
    contingency_raise_clearing_price NUMERIC,
    contingency_lower_clearing_price NUMERIC,
    regulation_raise_clearing_price NUMERIC,
    regulation_lower_clearing_price NUMERIC,
    rocof_clearing_price NUMERIC,
    failure_reason TEXT NULL,
    source_file TEXT,
    extracted_at TIMESTAMP NULL,
    loaded_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);


-- ============================================================
-- Facility SCADA
-- Grain: one row per dispatch interval x facility
-- Key: (dispatch_interval, facility_code)
-- ============================================================

CREATE TABLE staging.facility_scada (
    dispatch_interval TIMESTAMP,
    facility_code TEXT,
    average_mwh NUMERIC,
    source_file TEXT,
    extracted_at TIMESTAMP NULL,
    loaded_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    PRIMARY KEY (
        dispatch_interval,
        facility_code
    )
);


-- ============================================================
-- Facility reference
-- Grain: one row per facility in the current reference snapshot
-- Key: facility_code
--
-- Important:
-- This is a current reference snapshot, not a verified historical
-- 2025 facility dimension. Capacity/status fields must not be used
-- as historical 2025 facts without separate validation.
-- ============================================================

CREATE TABLE staging.facility_reference (
    facility_code TEXT PRIMARY KEY,
    participant_code TEXT,
    participant_name TEXT,
    facility_class TEXT,
    system_size_mw NUMERIC NULL,
    remaining_embedded_generator_capacity_mw NUMERIC NULL,
    reference_extracted_at TIMESTAMP NULL,
    loaded_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
