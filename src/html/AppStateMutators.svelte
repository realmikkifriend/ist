<script lang="ts">
    import { setContext } from "svelte";
    import {
        todoistData,
        displayTask,
        previousDisplayTask,
        displayTaskPending,
        errorFlash,
        taskActivity,
    } from "../stores/stores";
    import { userSettings } from "../stores/interface";
    import { calculateUpdatedTaskResources } from "../utils/processUtils";
    import { newFirstTask, clearToasts } from "../services/toastService";
    import AppMethods from "./AppMethods.svelte";
    import type { Task, UpdateDisplayTaskResult, TaskUpdates } from "../types/todoist";
    import type { TaskActivity } from "../types/activity";

    /**
     * Changes the selected context in user settings.
     * @param context - The context to set, or null to clear.
     */
    const changeSelectedContext = (context: { id: string; name: string } | null): void => {
        userSettings.update((settings) => ({ ...settings, selectedContext: context }));
    };

    /**
     * Sets the first due task and the previous first due task.
     * @param task - The task to set.
     */
    const setTask = (task: Task | null): void => {
        displayTask.set(task);
        previousDisplayTask.set(task);
    };

    /**
     * Clears the previous first due task.
     */
    const clearPreviousDisplayTask = () => {
        previousDisplayTask.set(null);
    };

    /**
     * Updates the todoistData store with new task resources.
     * @param taskUpdates - Array of tasks that have been updated.
     * @param deletedTaskIds - Array of task IDs that have been deleted.
     */
    const updateTodoistDataResources = (
        taskUpdates: TaskUpdates = [],
        deletedTaskIds: string[] = [],
    ): void => {
        todoistData.set(calculateUpdatedTaskResources($todoistData, taskUpdates, deletedTaskIds));
    };

    /**
     * Handles data updates from fetching the first due task.
     * @param updatedTodoistData - The data to be updated.
     * @param doClearContext - Whether to clear the selected context.
     */
    const handleDataUpdates = (
        updatedTodoistData: UpdateDisplayTaskResult["updatedTodoistData"],
        doClearContext: boolean,
    ): void => {
        if (updatedTodoistData) {
            todoistData.set(updatedTodoistData);
        }

        if (doClearContext) {
            changeSelectedContext(null);
        }
    };

    /**
     * Adds a new task activity entry to the store.
     * @param newActivityEntry - The new activity to add to entries.
     */
    const addTaskActivityEntry = (newActivityEntry: TaskActivity): void => {
        taskActivity.update((activities) => [...activities, newActivityEntry]);
    };

    /**
     * Handles displaying the task.
     * @param task - The task to display.
     * @param showNewTaskToast - Whether to show a new task toast.
     */
    const handleTaskDisplay = (task: Task | null, showNewTaskToast: boolean): void => {
        if (!task) {
            setTask(null);
            return;
        }

        if (showNewTaskToast && task.id !== $displayTask?.id) {
            newFirstTask((t) => setTask(t), task);
        } else {
            setTask(task);
            clearToasts(undefined, "info");
        }
    };

    /**
     * Delay before a pending determination shows the skeleton; determinations
     * that finish sooner swap the display directly, without a skeleton flash.
     */
    const SKELETON_DELAY_MS = 50;

    let skeletonTimerId: ReturnType<typeof setTimeout> | null = null;

    /**
     * Marks the display task as pending determination; the skeleton is shown
     * only if the determination is still pending after SKELETON_DELAY_MS.
     */
    const startTaskDetermination = (): void => {
        if (skeletonTimerId === null) {
            skeletonTimerId = setTimeout(() => {
                skeletonTimerId = null;
                displayTaskPending.set(true);
            }, SKELETON_DELAY_MS);
        }
    };

    /**
     * Marks the display task determination as finished (skeleton removed).
     */
    const finishTaskDetermination = (): void => {
        if (skeletonTimerId !== null) {
            clearTimeout(skeletonTimerId);
            skeletonTimerId = null;
        }
        displayTaskPending.set(false);
    };

    /**
     * Flashes the screen red; the flash clears itself after the animation.
     */
    const flashError = (): void => {
        errorFlash.set(true);
        setTimeout(() => {
            errorFlash.set(false);
        }, 600);
    };

    setContext("appStateMutators", {
        changeSelectedContext,
        setTask,
        clearPreviousDisplayTask,
        startTaskDetermination,
        finishTaskDetermination,
        flashError,
        updateTodoistDataResources,
        handleDataUpdates,
        addTaskActivityEntry,
        handleTaskDisplay,
    });
</script>

<AppMethods />
