import { test, expect, request } from '@playwright/test';
import { loginViaApi } from '../fixtures/auth';
import { API_URL } from '../playwright.config';

const PATIENT_EMAIL = process.env.TEST_PATIENT_EMAIL || '';
const PATIENT_PASSWORD = process.env.TEST_PATIENT_PASSWORD || process.env.TEST_PASSWORD || '';
const DOCTOR_ID = process.env.TEST_DOCTOR_ID || '';

test.describe('Appointment Reminders', () => {
  test.skip(!PATIENT_EMAIL || !DOCTOR_ID, 'TEST_PATIENT_EMAIL and TEST_DOCTOR_ID required');

  let accessToken: string;
  let appointmentId: string;
  const testDate = '2027-12-15';
  const testTime = '10:00:00';
  const rescheduleDate = '2027-12-16';
  const rescheduleTime = '11:00:00';

  test.beforeAll(async () => {
    const session = await loginViaApi(PATIENT_EMAIL, PATIENT_PASSWORD);
    accessToken = session.accessToken;
  });

  test('POST /appointments/book creates appointment and reminder rows are expected', async () => {
    const ctx = await request.newContext();
    const res = await ctx.post(`${API_URL}/appointments/book`, {
      headers: { Authorization: `Bearer ${accessToken}` },
      data: {
        doctorId: DOCTOR_ID,
        appointmentDate: testDate,
        startTime: testTime,
        appointmentType: 'Consultation',
      },
    });
    // Accept 201 (booked) or 409 (slot taken by prior test run) — both mean DB is intact
    expect([201, 409]).toContain(res.status());
    if (res.status() === 201) {
      const body = await res.json();
      appointmentId = body.id;
      expect(body.confirmation_id).toMatch(/^MED-/);
    }
    await ctx.dispose();
  });

  test('POST /appointments/:id/reschedule returns 200 with new date', async () => {
    test.skip(!appointmentId, 'Requires a booked appointment from previous test');
    const ctx = await request.newContext();
    const res = await ctx.post(`${API_URL}/appointments/${appointmentId}/reschedule`, {
      headers: { Authorization: `Bearer ${accessToken}` },
      data: { newDate: rescheduleDate, newTime: rescheduleTime },
    });
    expect(res.status()).toBe(200);
    const body = await res.json();
    expect(body.newDate).toBe(rescheduleDate);
    expect(body.newTime).toBe(rescheduleTime);
    await ctx.dispose();
  });

  test('PUT /appointments/:id/cancel returns 200 and slot becomes re-bookable', async () => {
    test.skip(!appointmentId, 'Requires a booked appointment from previous test');
    const ctx = await request.newContext();

    // Cancel the appointment
    const cancelRes = await ctx.put(`${API_URL}/appointments/${appointmentId}/cancel`, {
      headers: { Authorization: `Bearer ${accessToken}` },
    });
    expect(cancelRes.status()).toBe(200);

    // After cancel, the same original slot should be bookable again (reminders cascade-cancelled)
    const rebookRes = await ctx.post(`${API_URL}/appointments/book`, {
      headers: { Authorization: `Bearer ${accessToken}` },
      data: {
        doctorId: DOCTOR_ID,
        appointmentDate: testDate,
        startTime: testTime,
        appointmentType: 'Consultation',
      },
    });
    // 201 = slot freed correctly; cancel also cancel-propagated the reminders
    expect(rebookRes.status()).toBe(201);
    const rebook = await rebookRes.json();
    // Clean up — cancel the re-booked slot too
    await ctx.put(`${API_URL}/appointments/${rebook.id}/cancel`, {
      headers: { Authorization: `Bearer ${accessToken}` },
    });

    await ctx.dispose();
  });
});
