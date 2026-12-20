import { expect, test } from "@playwright/test";
import { loadApp, openAgenda, openSidebar } from "./helpers";
import { makeScenario } from "./scenarios";

test.describe("task search", () => {
    test("task search finds non-due tasks and summons the pick", async ({ page }) => {
        await loadApp(page, makeScenario());
        await expect(page.getByRole("heading", { name: "Alpha due task" })).toBeVisible();

        await openSidebar(page);
        await page.keyboard.press("/");
        const input = page.locator("#task_search_modal_input");
        await input.fill("delta");
        await expect(
            page.locator("#task_search_modal").getByText("Delta tomorrow task"),
        ).toBeVisible();
        await input.press("Enter");

        await expect(page.getByRole("heading", { name: "Delta tomorrow task" })).toBeVisible();
        await expect(input).toBeHidden();

        // A term that matches nothing shows the "No results..." state.
        await openSidebar(page);
        await page.keyboard.press("/");
        await input.fill("zzz");
        await expect(page.locator("#task_search_modal").getByText("No results...")).toBeVisible();
    });

    test("summoning from search switches an open agenda or stats view to the main view", async ({
        page,
    }) => {
        await loadApp(page, makeScenario());
        await expect(page.getByRole("heading", { name: "Alpha due task" })).toBeVisible();

        // Agenda open (the hamburger is hidden there, so open the sidebar with c).
        await openAgenda(page, "#today");
        await page.keyboard.press("c");
        await page.keyboard.press("/");
        const input = page.locator("#task_search_modal_input");
        await input.fill("delta");
        await input.press("Enter");
        await expect(page.locator("#agenda")).toBeHidden();
        await expect(page.getByRole("heading", { name: "Delta tomorrow task" })).toBeVisible();

        // Stats open, and the summoned task is already displayed: the view still switches.
        await page.evaluate(() => (window.location.hash = "#stats"));
        await expect(page.locator("#stats")).toBeVisible();
        await page.keyboard.press("c");
        await page.keyboard.press("/");
        await input.fill("delta");
        await input.press("Enter");
        await expect(page.locator("#stats")).toBeHidden();
        await expect(page.getByRole("heading", { name: "Delta tomorrow task" })).toBeVisible();
    });
});
