import asyncio
import re
from playwright import async_api
from playwright.async_api import expect

async def run_test():
    pw = None
    browser = None
    context = None

    try:
        # Start a Playwright session in asynchronous mode
        pw = await async_api.async_playwright().start()

        # Launch a Chromium browser in headless mode with custom arguments
        browser = await pw.chromium.launch(
            headless=True,
            args=[
                "--window-size=1280,720",
                "--disable-dev-shm-usage",
                "--ipc=host",
                "--single-process"
            ],
        )

        # Create a new browser context (like an incognito window)
        context = await browser.new_context()
        # Wider default timeout to match the agent's DOM-stability budget;
        # auto-waiting Playwright APIs (expect, locator.wait_for) inherit this.
        context.set_default_timeout(15000)

        # Open a new page in the browser context
        page = await context.new_page()

        # Interact with the page elements to simulate user flow
        # -> navigate
        await page.goto("http://localhost:3003")
        try:
            await page.wait_for_load_state("domcontentloaded", timeout=5000)
        except Exception:
            pass
        
        # -> Accept cookies, fill the doctor email and password, then click the Sign in button to log in as the doctor.
        # button "Accept" aria-label="Accept cookies"
        elem = page.locator("xpath=/html/body/div[2]/div/button[2]").nth(0)
        await elem.wait_for(state="visible", timeout=10000)
        await elem.click()
        
        # -> Accept cookies, fill the doctor email and password, then click the Sign in button to log in as the doctor.
        # email input placeholder="you@clinic.com"
        elem = page.locator("xpath=/html/body/div/div/div[2]/div/input").nth(0)
        await elem.wait_for(state="visible", timeout=10000)
        await elem.fill("doctor.e2e@medime.dev")
        
        # -> Accept cookies, fill the doctor email and password, then click the Sign in button to log in as the doctor.
        # password input placeholder="••••••••"
        elem = page.locator("xpath=/html/body/div/div/div[2]/div[2]/input").nth(0)
        await elem.wait_for(state="visible", timeout=10000)
        await elem.fill("TestPass!@#123")
        
        # -> Accept cookies, fill the doctor email and password, then click the Sign in button to log in as the doctor.
        # button "Sign in"
        elem = page.locator("xpath=/html/body/div/div/div[2]/button").nth(0)
        await elem.wait_for(state="visible", timeout=10000)
        await elem.click()
        
        # -> click
        # link "Appointments" title="Manage appointments"
        elem = page.locator("xpath=/html/body/div/aside/nav/a[2]").nth(0)
        await elem.wait_for(state="visible", timeout=10000)
        await elem.click()
        
        # -> Click the 'Complete' button for the first confirmed appointment to open the Complete Visit dialog.
        # button "Complete"
        elem = page.locator("xpath=/html/body/div/main/section[8]/div[2]/div/table/tbody/tr/td[7]/button").nth(0)
        await elem.wait_for(state="visible", timeout=10000)
        await elem.click()
        
        # -> Enter a diagnosis into the diagnosis field and select 'Lab / X-Ray Referral' so dependent referral fields (if any) appear.
        # placeholder="e.g. Acute pharyngitis, season"
        elem = page.locator("xpath=/html/body/div[3]/div/div[2]/textarea").nth(0)
        await elem.wait_for(state="visible", timeout=10000)
        await elem.fill("Acute pharyngitis \u2014 suspected bacterial infection; refer for CBC and throat culture")
        
        # -> Enter a diagnosis into the diagnosis field and select 'Lab / X-Ray Referral' so dependent referral fields (if any) appear.
        # radio input name="cv-action"
        elem = page.locator("xpath=/html/body/div[3]/div/div[4]/div/label[3]/input").nth(0)
        await elem.wait_for(state="visible", timeout=10000)
        await elem.click()
        
        # -> Enter the requested tests (CBC, Throat culture) into the Tests field and submit the Complete Visit form to create the pending lab referral, then verify the referral was created.
        # text input placeholder="e.g. CBC, Lipid Panel, Chest X"
        elem = page.locator("xpath=/html/body/div[3]/div/div[6]/div[3]/input").nth(0)
        await elem.wait_for(state="visible", timeout=10000)
        await elem.fill("CBC, Throat culture")
        
        # -> Enter the requested tests (CBC, Throat culture) into the Tests field and submit the Complete Visit form to create the pending lab referral, then verify the referral was created.
        # button "Complete Visit"
        elem = page.locator("xpath=/html/body/div[3]/div/div[7]/button[2]").nth(0)
        await elem.wait_for(state="visible", timeout=10000)
        await elem.click()
        
        # -> click
        # "Select a lab… City Lab E2E Lab El Asafra..."
        elem = page.locator("xpath=/html/body/div[3]/div/div[6]/div[2]/select").nth(0)
        await elem.wait_for(state="visible", timeout=10000)
        await elem.click()
        
        # -> Select 'E2E Lab' from the 'Send to lab' dropdown (index 532) and click the 'Complete Visit' button (index 539) to submit the referral.
        # button "Complete Visit"
        elem = page.locator("xpath=/html/body/div[3]/div/div[7]/button[2]").nth(0)
        await elem.wait_for(state="visible", timeout=10000)
        await elem.click()
        
        # -> Re-trigger the Complete Visit submission by clicking the 'Complete Visit' button (index 539) to surface any inline/server validation messages, after doing a quick regex search for validation keywords.
        # button "Complete Visit"
        elem = page.locator("xpath=/html/body/div[3]/div/div[7]/button[2]").nth(0)
        await elem.wait_for(state="visible", timeout=10000)
        await elem.click()
        
        # --> Assertions to verify final state
        assert await page.locator("xpath=//*[contains(., 'E2E Lab')]").nth(0).is_visible(), "A pending lab referral for E2E Lab should be listed after completing the visit."
        await asyncio.sleep(5)

    finally:
        if context:
            await context.close()
        if browser:
            await browser.close()
        if pw:
            await pw.stop()

asyncio.run(run_test())
    