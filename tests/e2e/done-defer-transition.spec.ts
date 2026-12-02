import { expect, test } from "@playwright/test";
import { failTodoistRoutes } from "./mock-failures";
import { clickDoneButton, loadApp } from "./helpers";
import { makeScenario } from "./scenarios";

// Scenario: "Completing or deferring shows the next due task as soon as it is
// determined" in tests/desired_behavior.feature.
test.describe("done & defer transition", () => {
    test("done keeps the displayed task until the next task is determined, with a skeleton only on delay", async ({
        page,
    }) => {
        const handle = await loadApp(page, makeScenario());
        await expect(page.getByRole("heading", { name: "Alpha due task" })).toBeVisible();

        // Slow the done call and the post-done refresh.
        await page.route("**/api.todoist.com/api/v1/**", async (route) => {
            const request = route.request();
            const pathname = new URL(request.url()).pathname;
            if (request.method() === "POST" && /\/tasks\/[^/]+\/close$/.test(pathname)) {
                await new Promise((resolve) => setTimeout(resolve, 1500));
            } else if (request.method() === "GET" && pathname.endsWith("/tasks")) {
                await new Promise((resolve) => setTimeout(resolve, 2500));
            }
            await route.fallback();
        });

        await clickDoneButton(page);

        // The displayed task stays on screen while the done call is in flight
        // (no immediate skeleton).
        expect(await page.locator(".task-skeleton").count()).toBe(0);
        await expect(page.getByRole("heading", { name: "Alpha due task" })).toBeVisible();

        // The skeleton appears only once determining the next task outlasts
        // the delay threshold.
        await expect(page.locator(".task-skeleton")).toBeVisible({ timeout: 2500 });

        // The next task is determined from the local list as soon as the done
        // call resolves — before the slow background refresh finishes.
        await expect(page.getByRole("heading", { name: "Beta due task" })).toBeVisible({
            timeout: 2500,
        });
        await expect(page.locator(".task-skeleton")).toBeHidden();

        await expect(page.getByRole("button", { name: "Task marked done." })).toBeVisible();
        expect(handle.closes()).toContain("task-alpha");
    });

    test("the skeleton is not shown when the next task is determined quickly", async ({ page }) => {
        // Record whether the skeleton ever enters the DOM during the test.
        await page.addInitScript(() => {
            new MutationObserver(() => {
                const el = document.documentElement;
                if (!el) return;
                if (!("skeletonShown" in el.dataset)) el.dataset.skeletonShown = "0";
                if (document.querySelector(".task-skeleton")) el.dataset.skeletonShown = "1";
            }).observe(document, { childList: true, subtree: true });
        });

        await loadApp(page, makeScenario());
        await expect(page.getByRole("heading", { name: "Alpha due task" })).toBeVisible();

        // Let the display debounce expire so the task change is not suppressed.
        await page.waitForTimeout(2300);

        await clickDoneButton(page);
        await expect(page.getByRole("heading", { name: "Beta due task" })).toBeVisible();

        expect(await page.evaluate(() => document.documentElement.dataset.skeletonShown)).toBe("0");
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
