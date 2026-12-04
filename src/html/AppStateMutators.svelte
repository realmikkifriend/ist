<script lang="ts">
    import { setContext } from "svelte";
    import {
        todoistData,
        displayTask,
        previousDisplayTask,
        displayTaskPending,
        nextDisplayTask,
        errorFlash,
        greyFlash,
        taskActivity,
    } from "../stores/stores";
    import { userSettings } from "../stores/interface";
    import { calculateUpdatedTaskResources } from "../utils/processUtils";
    import { newFirstTask, clearToasts } from "../services/toastService";
    import { computeNextTask } from "../services/firstTaskService";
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
            newFirstTask((t) => {
                setTask(t);
                refreshPreselection();
            }, task);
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

    /**
     * Displays the pre-selected next task instantly (at done/defer click
     * time), without touching previousDisplayTask, so the post-action
     * confirmation recompute neither toasts nor reuses the pre-selection.
     * @param task - The pre-selected next task to display.
     */
    const displayPreselectedTask = (task: Task): void => {
        displayTask.set(task);
    };

    /**
     * Recomputes the pre-selected next task (fire-and-forget) after the
     * displayed task changed, so the following done/defer can show it
     * instantly.
     */
    const refreshPreselection = (): void => {
        void computeNextTask().then((nextTask) => nextDisplayTask.set(nextTask));
    };

    /**
     * Flashes the screen grey (the pre-selected task was substituted); the
     * flash clears itself after the animation.
     */
    const flashGrey = (): void => {
        greyFlash.set(true);
        setTimeout(() => {
            greyFlash.set(false);
        }, 600);
    };

    /**
     * Shows the pre-selected next task instantly at done/defer click time;
     * starts the skeleton determination when no next task was pre-computed
     * (e.g. the task being done/deferred is the last known one).
     * @returns The pre-selected task shown instantly, or null when the
     *   skeleton path was taken.
     */
    const showPreselectedOrSkeleton = (): Task | null => {
        const preselected = $nextDisplayTask;
        if (preselected) {
            displayPreselectedTask(preselected);
            refreshPreselection();
            return preselected;
        }
        startTaskDetermination();
        return null;
    };

    setContext("appStateMutators", {
        changeSelectedContext,
        setTask,
        clearPreviousDisplayTask,
        startTaskDetermination,
        finishTaskDetermination,
        flashError,
        flashGrey,
        displayPreselectedTask,
        refreshPreselection,
        showPreselectedOrSkeleton,
        updateTodoistDataResources,
        handleDataUpdates,
        addTaskActivityEntry,
        handleTaskDisplay,
    });
</script>

<AppMethods />
