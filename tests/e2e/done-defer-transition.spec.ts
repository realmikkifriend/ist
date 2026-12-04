import { expect, test, type Page } from "@playwright/test";
import { failTodoistRoutes } from "./mock-failures";
import { clickDoneButton, loadApp } from "./helpers";
import { makeScenario } from "./scenarios";
import { dueObject, makeTask } from "./mock-data";

/**
 * Records on the document element whether the skeleton ever enters the DOM
 * during the test, so tests can assert it was (or was not) shown.
 * @param {Page} page - The Playwright page.
 */
async function trackSkeleton(page: Page): Promise<void> {
    await page.addInitScript(() => {
        new MutationObserver(() => {
            const el = document.documentElement;
            if (!el) return;
            if (!("skeletonShown" in el.dataset)) el.dataset.skeletonShown = "0";
            if (document.querySelector(".task-skeleton")) el.dataset.skeletonShown = "1";
        }).observe(document, { childList: true, subtree: true });
    });
}

/**
 * Delays the done (close) call so tests can observe the UI while the API
 * round-trip is still in flight.
 * @param {Page} page - The Playwright page.
 */
async function slowDoneRoute(page: Page): Promise<void> {
    await page.route("**/api.todoist.com/api/v1/**", async (route) => {
        const request = route.request();
        const pathname = new URL(request.url()).pathname;
        if (request.method() === "POST" && /\/tasks\/[^/]+\/close$/.test(pathname)) {
            const { promise, resolve } = Promise.withResolvers<void>();
            setTimeout(resolve, 1500);
            await promise;
        }
        await route.fallback();
    });
}

// Scenario: "Completing or deferring instantly shows the pre-selected next
// due task" in tests/desired_behavior.feature.
test.describe("done & defer transition", () => {
    test("done shows the pre-selected next task instantly, without a skeleton", async ({
        page,
    }) => {
        await trackSkeleton(page);
        const handle = await loadApp(page, makeScenario());
        await expect(page.getByRole("heading", { name: "Alpha due task" })).toBeVisible();

        // Slow the done call: the pre-selected next task must still appear at once.
        await slowDoneRoute(page);

        await clickDoneButton(page);

        // The pre-selected next task is displayed instantly — no skeleton flash.
        await expect(page.getByRole("heading", { name: "Beta due task" })).toBeVisible();
        expect(await page.evaluate(() => document.documentElement.dataset.skeletonShown)).toBe("0");

        await expect(page.getByRole("button", { name: "Task marked done." })).toBeVisible();
        expect(handle.closes()).toContain("task-alpha");
    });

    test("the skeleton is shown when the next task was not pre-computed", async ({ page }) => {
        await trackSkeleton(page);

        // Serve only the displayed task: nothing follows it, so no next task
        // can be pre-computed and the done click falls back to the skeleton.
        const now = Date.now();
        const handle = await loadApp(
            page,
            makeScenario({
                tasks: [
                    makeTask("task-alpha", "Alpha due task", {
                        priority: 4,
                        due: dueObject(new Date(now - 90 * 60 * 1000)),
                    }),
                ],
            }),
        );
        await expect(page.getByRole("heading", { name: "Alpha due task" })).toBeVisible();
        await slowDoneRoute(page);

        await clickDoneButton(page);

        // No pre-selection: the skeleton is shown while the done call is in flight.
        await expect(page.locator(".task-skeleton")).toBeVisible();
        expect(await page.evaluate(() => document.documentElement.dataset.skeletonShown)).toBe("1");

        // The API reveals more tasks: the next task is displayed once the
        // background refresh serves them.
        handle.setTasks([
            makeTask("task-beta", "Beta due task", {
                priority: 3,
                due: dueObject(new Date(now - 45 * 60 * 1000)),
            }),
        ]);
        await expect(page.getByRole("heading", { name: "Beta due task" })).toBeVisible({
            timeout: 5000,
        });
    });

    test("a server-confirmed next task that differs flashes grey and substitutes", async ({
        page,
    }) => {
        const handle = await loadApp(page, makeScenario());
        await expect(page.getByRole("heading", { name: "Alpha due task" })).toBeVisible();

        // Slow the done call so a manual refresh can land before the confirmation.
        await slowDoneRoute(page);

        await clickDoneButton(page);
        // The pre-selected next task appears instantly…
        await expect(page.getByRole("heading", { name: "Beta due task" })).toBeVisible();

        // …then a manual refresh reveals an earlier-due task (Zeta) while the
        // done call is still in flight.
        handle.setTasks([
            makeTask("task-zeta", "Zeta due task", {
                priority: 4,
                due: dueObject(new Date(Date.now() - 2 * 60 * 60 * 1000)),
            }),
        ]);
        await page.keyboard.press("r");
        await expect(page.getByRole("heading", { name: "Zeta due task" })).toBeVisible();

        // The done confirmation now differs from the pre-selected task → grey flash.
        await expect(page.locator(".grey-flash")).toBeVisible();
    });

    test("done failure flashes red, then the first due task is recalculated and displayed", async ({
        page,
    }) => {
        await loadApp(page, makeScenario());
        await failTodoistRoutes(page, { done: ["task-alpha"] });
        await expect(page.getByRole("heading", { name: "Alpha due task" })).toBeVisible();

        await clickDoneButton(page);

        await expect(page.locator(".error-flash")).toBeVisible();
        await expect(page.getByRole("button", { name: "Failed to mark task done." })).toBeVisible();
        await expect(page.getByRole("heading", { name: "Alpha due task" })).toBeVisible();
    });
});
