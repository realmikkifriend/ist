import { expect, test } from "@playwright/test";
import { failTodoistRoutes } from "./mock-failures";
import { clickDoneButton, loadApp } from "./helpers";
import { makeScenario } from "./scenarios";

// Scenario: "Completing or deferring replaces the displayed task immediately"
// and "Done or defer fails" in tests/desired_behavior.feature.
test.describe("done & defer transition", () => {
    test("done immediately replaces the displayed task with a skeleton, then shows the next task", async ({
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

        // The displayed task is replaced by the skeleton immediately (no animation).
        await expect(page.locator(".task-skeleton")).toBeVisible();
        await expect(page.getByRole("heading", { name: "Alpha due task" })).toHaveCount(0);

        // The next task is determined from the local list as soon as the done
        // call resolves — before the slow background refresh finishes.
        await expect(page.getByRole("heading", { name: "Beta due task" })).toBeVisible({
            timeout: 2000,
        });
        await expect(page.locator(".task-skeleton")).toBeHidden();

        await expect(page.getByRole("button", { name: "Task marked done." })).toBeVisible();
        expect(handle.closes()).toContain("task-alpha");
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
