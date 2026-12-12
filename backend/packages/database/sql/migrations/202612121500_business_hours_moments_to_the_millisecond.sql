-- ====================================================================
-- Migration: 202612121500_business_hours_moments_to_the_millisecond.sql
-- Date: 2026-12-12 15:00
-- Purpose: The weekly hours of a salon (salons."businessHours", a JSON
--          list with an entry per day of the week) were stored as the
--          client wrote them, and so were the two moments of the period
--          an entry is in effect (effectivePeriod.startDate and
--          endDate): with or without a fraction of a second, of any
--          number of digits. Every other moment of the API is written to
--          the millisecond (2026-11-01T00:00:00.000Z), and the hours now
--          are too: a request is stored so, and the stored hours are
--          checked against that form whenever a salon is read, so a
--          salon whose hours kept another could not be read.
--
--          Each such moment is written again to the millisecond: no
--          fraction becomes .000, a shorter one is filled with zeros, a
--          longer one is cut after the third digit. That is what the API
--          makes of a moment of a request, and the moment stays the
--          same.
--
--          Only lists are touched, in them only the entries that are
--          objects, and in those only the two moments, when they are
--          texts in the form the API took (YYYY-MM-DDTHH:MM:SS, a
--          fraction or none, and Z). A value of another shape stays as
--          it is: it did not match the model before either. "updatedAt"
--          stays, because nobody changed the salon.
-- Idempotent: a salon whose moments are all to the millisecond is not
--          written.
-- ====================================================================

UPDATE salons
SET "businessHours" = (
  SELECT jsonb_agg(
    CASE jsonb_typeof(entry -> 'effectivePeriod')
      WHEN 'object' THEN jsonb_set(
        entry,
        '{effectivePeriod}',
        (entry -> 'effectivePeriod') || (
          SELECT coalesce(
            jsonb_object_agg(
              period.key,
              to_jsonb(
                left(period.value #>> '{}', 19)
                || '.'
                || rpad(
                  coalesce(
                    substring(period.value #>> '{}' FROM '^.{19}\.([0-9]{1,3})'),
                    ''
                  ),
                  3,
                  '0'
                )
                || 'Z'
              )
            ),
            '{}'::jsonb
          )
          FROM jsonb_each(entry -> 'effectivePeriod') AS period (key, value)
          WHERE period.key IN ('startDate', 'endDate')
            AND jsonb_typeof(period.value) = 'string'
            AND period.value #>> '{}'
              ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(\.[0-9]+)?Z$'
        )
      )
      ELSE entry
    END
    ORDER BY position
  )
  FROM jsonb_array_elements("businessHours")
    WITH ORDINALITY AS hours (entry, position)
)
WHERE CASE jsonb_typeof("businessHours")
  WHEN 'array' THEN EXISTS (
    SELECT 1
    FROM jsonb_array_elements("businessHours") AS hours (entry),
      jsonb_each(
        CASE jsonb_typeof(entry -> 'effectivePeriod')
          WHEN 'object' THEN entry -> 'effectivePeriod'
          ELSE '{}'::jsonb
        END
      ) AS period (key, value)
    WHERE period.key IN ('startDate', 'endDate')
      AND jsonb_typeof(period.value) = 'string'
      AND period.value #>> '{}'
        ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(\.[0-9]+)?Z$'
      AND period.value #>> '{}' !~ '\.[0-9]{3}Z$'
  )
  ELSE false
END;
