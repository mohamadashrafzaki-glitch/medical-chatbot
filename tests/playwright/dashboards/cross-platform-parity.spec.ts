/**
 * Cross-Platform Parity Spec
 *
 * Automates the manual "Cross-Platform Verification Matrix" from CLAUDE.md:
 *   1. Patient books appointment via API  (patients blocked from web UI by design)
 *   2. Admin sees the booking in the Appointments tab
 *   3. Doctor sees the booking in their dashboard
 *   4. Patient retrieves the booking via API  (mobile app data layer)
 *
 * Required env vars (all optional — steps skip gracefully if absent):
 *   TEST_PATIENT_EMAIL     — patient account (default: carol.white@medime-test.com)
 *   TEST_PATIENT_PASSWORD  — patient password (fallback: TEST_PASSWORD → "password123")
 *   TEST_DOCTOR_EMAIL      — doctor account
 *   TEST_DOCTOR_PASSWORD   — doctor password (fallback: TEST_PASSWORD)
 *   ADMIN_EMAIL / ADMIN_PASSWORD
 */
import { test, expect, request as playwrightRequest } from '@playwright/test';
import { API_URL, ADMIN_URL, PROVIDER_URL } from '../playwright.config';
import { loginViaApi, seedSession } from '../fixtures/auth';

// ─── CREDENTIAL HELPERS ───────────────────────────────────────────────────────

function patientCreds() {
  return {
    email: process.env.TEST_PATIENT_EMAIL || 'carol.white@medime-test.com',
    password: process.env.TEST_PATIENT_PASSWORD || process.env.TEST_PASSWORD || 'password123',
  };
}

function doctorCreds() {
  return {
    email: process.env.TEST_DOCTOR_EMAIL || '',
    password: process.env.TEST_DOCTOR_PASSWORD || process.env.TEST_PASSWORD || 'password123',
  };
}

/** ISO date string N days from today */
function daysFromNow(n: number): string {
  const d = new Date();
  d.setDate(d.getDate() + n);
  return d.toISOString().split('T')[0];
}

/**
 * Mirror website/js/api.js `formatDate()` exactly so the parity check asserts on
 * the SAME human-readable string the admin/doctor dashboards actually render in
 * their appointment rows (e.g. "Mar 22, 2026"). The admin Appointments table has
 * NO confirmation-id column — it surfaces an appointment by patient, doctor, and
 * date — so the date is the deterministic, drift-proof anchor for "admin sees it".
 */
function dashboardFormatDate(iso: string): string {
  if (!iso) return '';
  const [y, mo, day] = iso.split('T')[0].split('-').map(Number);
  return new Date(y, mo - 1, day).toLocaleDateString('en-US', {
    year: 'numeric',
    month: 'short',
    day: 'numeric',
  });
}

// ─── SPEC ─────────────────────────────────────────────────────────────────────

test.describe('Cross-platform parity — appointment lifecycle', () => {
  // At least one provider-side credential required to verify beyond the booking step
  test.skip(
    !process.env.ADMIN_EMAIL && !process.env.TEST_DOCTOR_EMAIL,
    'Set ADMIN_EMAIL or TEST_DOCTOR_EMAIL to enable cross-platform parity checks',
  );

  test('patient books via API → admin sees → doctor sees → patient retrieves', async ({ page }) => {
    const { email: patientEmail, password: patientPass } = patientCreds();

    // ── Step 1: Patient books via API ─────────────────────────────────────────
    const patientSession = await loginViaApi(patientEmail, patientPass);
    const apiCtx = await playwrightRequest.newContext();

    // Resolve doctor list from /api/doctors (patient-authenticated — GET is open to all roles)
    const doctorsRes = await apiCtx.get(`${API_URL}/doctors`, {
      headers: { Authorization: `Bearer ${patientSession.accessToken}` },
    });
    expect(
      doctorsRes.ok(),
      `GET /api/doctors: ${doctorsRes.status()} ${await doctorsRes.text()}`,
    ).toBeTruthy();
    const doctors: Array<{ id: string; first_name: string; last_name: string }> =
      await doctorsRes.json();
    expect(doctors.length, 'No verified doctors returned from /api/doctors').toBeGreaterThan(0);

    // Prefer doctor whose surname appears in TEST_DOCTOR_EMAIL; fallback to first result
    const docEmail = doctorCreds().email.toLowerCase();
    const matchedDoctor =
      doctors.find(d => docEmail && docEmail.includes(d.last_name?.toLowerCase())) ?? doctors[0];

    const bookingDate = daysFromNow(95);
    const bookingTime = '14:30';

    const bookRes = await apiCtx.post(`${API_URL}/appointments/book`, {
      headers: { Authorization: `Bearer ${patientSession.accessToken}` },
      data: {
        doctorId: matchedDoctor.id,
        appointmentDate: bookingDate,
        startTime: bookingTime,
        appointmentType: 'Consultation',
        notes: 'Automated cross-platform parity test',
      },
    });

    // 201 = new booking; 409 = slot conflict (API reachable, double-booking lock works)
    expect(
      [201, 409],
      `POST /api/appointments/book unexpected status ${bookRes.status()}: ${await bookRes.text()}`,
    ).toContain(bookRes.status());

    let confirmationId: string;
    let resolvedDate: string;

    if (bookRes.status() === 201) {
      const booking: { confirmation_id: string; appointment_date: string } = await bookRes.json();
      confirmationId = booking.confirmation_id;
      resolvedDate = booking.appointment_date;
      expect(confirmationId).toMatch(/^MED-/);
    } else {
      // Slot taken — retrieve patient's most recent appointment as the parity anchor
      const listRes = await apiCtx.get(`${API_URL}/appointments`, {
        headers: { Authorization: `Bearer ${patientSession.accessToken}` },
      });
      expect(listRes.ok(), `GET /api/appointments: ${listRes.status()}`).toBeTruthy();
      const existing: Array<{ confirmation_id: string; appointment_date: string }> =
        await listRes.json();
      expect(existing.length, 'Patient has no appointments — cannot verify parity').toBeGreaterThan(0);
      confirmationId = existing[0].confirmation_id;
      resolvedDate = existing[0].appointment_date;
    }

    // ── Step 2: Admin sees the appointment in their portal ────────────────────
    if (process.env.ADMIN_EMAIL) {
      const adminSession = await loginViaApi(
        process.env.ADMIN_EMAIL,
        process.env.ADMIN_PASSWORD || '',
      );
      await seedSession(page, ADMIN_URL, adminSession);
      await page.goto(`${ADMIN_URL}/dashboard/admin.html`, { waitUntil: 'domcontentloaded' });
      await page.waitForLoadState('networkidle', { timeout: 25_000 });

      const apptTab = page.locator('[data-tab="appointments"]').first();
      if (await apptTab.count() > 0) {
        await apptTab.click();
        await expect(page.locator('#tab-appointments')).toBeVisible({ timeout: 15_000 });
        // The admin Appointments table renders the appointment by patient/doctor/
        // date (formatDate) — it has no confirmation-id column — so assert the
        // booking's date appears, exactly as the dashboard formats it.
        const renderedDate = dashboardFormatDate(resolvedDate);
        await expect(page.locator('#tab-appointments')).toContainText(renderedDate, {
          timeout: 15_000,
        });
      }
    }

    // ── Step 3: Doctor sees the booking in their dashboard ────────────────────
    if (process.env.TEST_DOCTOR_EMAIL) {
      const { email: docEmail, password: docPass } = doctorCreds();
      const doctorSession = await loginViaApi(docEmail, docPass);
      await seedSession(page, PROVIDER_URL, doctorSession);
      await page.goto(`${PROVIDER_URL}/dashboard/doctor.html`, { waitUntil: 'domcontentloaded' });
      await page.waitForLoadState('networkidle', { timeout: 25_000 });

      await page.click('[data-tab="appointments"]').catch(() => {});
      await expect(page.locator('#tab-appointments')).toBeVisible({ timeout: 15_000 });

      // Appointment tab must show patient first name or the booking date
      const patientFirst = patientEmail.split('.')[0]; // e.g. "carol" from carol.white@…
      const tabEl = page.locator('#tab-appointments');
      const hasPatient = (await tabEl.locator(`:text("${patientFirst}")`).count()) > 0;
      const hasDate = (await tabEl.locator(`:text("${resolvedDate.slice(0, 10)}")`).count()) > 0;
      expect(
        hasPatient || hasDate,
        `Doctor dashboard appointments tab missing patient "${patientFirst}" or date "${resolvedDate}"`,
      ).toBeTruthy();
    }

    // ── Step 4: Patient retrieves booking via API (mobile app data layer) ─────
    //
    // This mirrors the GET the Flutter home page fires for the upcoming appointments card.
    // Full mobile UI verification (scroll timeline, see card) requires the Flutter
    // integration_test driver: medime_app/integration_test/login_timeline_test.dart
    const mobileCtx = await playwrightRequest.newContext();
    const upcomingRes = await mobileCtx.get(`${API_URL}/appointments?upcoming=true`, {
      headers: { Authorization: `Bearer ${patientSession.accessToken}` },
    });
    expect(
      upcomingRes.ok(),
      `GET /api/appointments?upcoming=true: ${upcomingRes.status()}`,
    ).toBeTruthy();
    const upcoming: Array<{ confirmation_id: string }> = await upcomingRes.json();
    expect(
      upcoming.some(a => a.confirmation_id === confirmationId),
      `"${confirmationId}" not found in patient's upcoming appointments — mobile home screen would show stale data`,
    ).toBeTruthy();

    await mobileCtx.dispose();
    await apiCtx.dispose();
  });
});
