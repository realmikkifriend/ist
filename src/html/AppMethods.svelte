<script lang="ts">
    import { onMount, setContext, getContext } from "svelte";
    import { on } from "svelte/events";
    import { todoistData, todoistError, displayTask } from "../stores/stores";
    import { userSettings, hashStore } from "../stores/interface";
    import { debounceState } from "../services/firstTaskService";
    import { updateDisplayTask } from "../services/firstTaskService";
    import { refreshData } from "../services/updateService";
    import AppCompose from "./AppCompose.svelte";
    import type { Task, UpdateDisplayTaskResult } from "../types/todoist";
    import type { AppStateMutatorsContext, HandlerMethodsContext } from "../types/methods";

    let isSpinning = $state(false);

    const {
        changeSelectedContext,
        clearPreviousDisplayTask,
        setTask,
        handleDataUpdates,
        handleTaskDisplay,
        refreshPreselection,
        flashGrey,
        finishTaskDetermination,
    } = getContext<AppStateMutatorsContext>("appStateMutators");

    $effect(() => {
        if ($userSettings.selectedContext || $todoistData.dueTasks) {
            void updateDisplayedTask();
        }
    });

    /**
     * Refreshes Todoist data and manages the spinning state.
     * @returns Promise that resolves when data is refreshed and spinning state is updated.
     */
    const handleRefresh = async (): Promise<void> => {
        isSpinning = true;
        const result = await refreshData();
        if (result.status === "success") {
            todoistData.set(result.data);
        } else {
            todoistError.set(
                typeof result.error === "string" ? result.error : result.error.message,
            );
        }
        isSpinning = false;
    };

    // A persisted summoned task is cleared on load, so the app takes the
    // normal load path (initial refresh + first-due task) instead of keeping
    // the stale summoned task and skipping the refresh.
    if ($displayTask?.summoned) {
        displayTask.set(null);
    }

    let dataPromise: Promise<void> = $state(handleRefresh());

    /**
     * Updates the displayed task.
     * @returns Promise that resolves with the newly displayed task, or null.
     */
    const updateDisplayedTask = async (): Promise<Task | null> => {
        const { task, showNewTaskToast, doClearContext, updatedTodoistData } =
            await updateDisplayTask();

        handleDataUpdates(updatedTodoistData, doClearContext);
        handleTaskDisplay(task, showNewTaskToast);
        refreshPreselection();
        return task;
    };

    /**
     * Confirms the displayed task after a done/defer action: recalculates
     * the first due task from the updated local list and flashes grey when it
     * differs from the pre-selected task shown at click time.
     * @param preselected - The pre-selected task shown at click time.
     * @param actionSucceeded - Whether the Todoist API call succeeded.
     */
    const confirmDisplayedTask = async (
        preselected: Task | null,
        actionSucceeded: boolean,
    ): Promise<void> => {
        const confirmedTask = await updateDisplayedTask();
        if (actionSucceeded && preselected && confirmedTask?.id !== preselected.id) {
            flashGrey();
        }
        finishTaskDetermination();
    };

    /**
     * Handles clicking on a context button.
     * Updates the selected context in user settings.
     * @param contextId - The ID of the context that was clicked.
     */
    function handleContextChange(contextId: string | null): void {
        debounceState.clearDebounceTimeout();

        // Context changes are user-initiated, so clear the previous first-due task to
        // suppress the "new first-due task" toast on the re-display (like done/defer).
        clearPreviousDisplayTask();

        const isCurrentlySelected = $userSettings.selectedContext?.id === contextId;
        const newSelectedContext = isCurrentlySelected
            ? null
            : contextId
              ? {
                    id: contextId,
                    name: $todoistData.contexts.find((c) => c.id === contextId)?.name || "",
                }
              : null;

        changeSelectedContext(newSelectedContext);
    }

    /**
     * Performs the summon action for a task.
     * @param task - The task to summon.
     * @returns The result of updating the first due task.
     */
    async function performSummon(task: Task): Promise<UpdateDisplayTaskResult> {
        debounceState.clearDebounceTimeout();
        const currentDisplayTaskWasSummoned = $displayTask?.summoned;

        task.summoned = currentDisplayTaskWasSummoned || window.location.hash || "#";

        const result = await updateDisplayTask(task);
        setTask(result.task);
        refreshPreselection();
        return result;
    }

    /**
     * Summon a task as the first due task.
     * @param task - The task to summon.
     * @returns The summoned task.
     */
    export async function summonTask(task: Task): Promise<UpdateDisplayTaskResult> {
        if (!task.displayed) {
            return performSummon(task);
        }
        return {
            task: $displayTask,
            showNewTaskToast: false,
            doClearContext: false,
            dueTasks: $todoistData.dueTasks,
        };
    }

    setContext<HandlerMethodsContext>("handlerMethods", {
        handleRefresh,
        handleContextChange,
        updateDisplayedTask,
        confirmDisplayedTask,
        summonTask,
    });

    /**
     * Sets up hash change listener and periodic refresh on mount.
     * @returns {() => void} Cleanup function to remove interval and event listener.
     */
    onMount(() => {
        /**
         * Updates the hash store with the current window location hash.
         * @returns Current browser location.
         */
        const updateHash = () => hashStore.set(window.location.hash);

        on(window, "hashchange", updateHash);

        updateHash();

        const interval = setInterval(() => {
            void handleRefresh();
        }, 300000);

        return () => {
            clearInterval(interval);
            window.removeEventListener("hashchange", updateHash);
        };
    });
</script>

<AppCompose {dataPromise} {isSpinning} />
