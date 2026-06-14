-- Migration 057: add 'confirmed' and 'ready' labels to order_status enum
-- ============================================================================
-- Bug BUG-PHARM-ORDERSTATUS-DB-001: pharmacy.routes.js ALLOWED_ORDER_STATUSES
-- and the pharmacy UI use 'confirmed' and 'ready', but the order_status enum
-- only had (pending,processing,shipped,delivered,cancelled). A
-- PUT /api/pharmacy/orders/:id/status {status:ready|confirmed} therefore raised
-- Postgres 22P02 (invalid input value for enum) -> HTTP 500. This adds the two
-- missing labels in their intended logical positions.
--
-- Safe to re-run: each statement uses ADD VALUE IF NOT EXISTS, so applying this
-- migration more than once is a no-op (no error if the label already exists).
--
-- IMPORTANT: ALTER TYPE ... ADD VALUE cannot run inside a transaction block.
-- This file intentionally contains NO BEGIN/COMMIT and each ADD VALUE is its own
-- top-level statement. Do not wrap these in a transaction.
-- ============================================================================

ALTER TYPE order_status ADD VALUE IF NOT EXISTS 'confirmed' BEFORE 'processing';

ALTER TYPE order_status ADD VALUE IF NOT EXISTS 'ready' AFTER 'processing';
