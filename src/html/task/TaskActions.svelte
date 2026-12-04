<script lang="ts">
    import { getContext } from "svelte";
    import { shortcut } from "@svelte-put/shortcut";
    import { DateTime } from "luxon";
    import {
        Icon,
        CalendarDateRange,
        Check,
        Calendar as CalendarIcon,
        Clock,
    } from "svelte-hero-icons";
    import { success, error } from "../../services/toastService";
    import { handleTaskDefer, handleTaskDone } from "../../services/taskHandlerService";
    import { debounceState } from "../../services/firstTaskService";
    import type { Task } from "../../types/todoist";
    import type { AppStateMutatorsContext, HandlerMethodsContext } from "../../types/methods";
    import type { TaskActivity } from "../../types/activity";

    let {
        task,
        openModal,
    }: {
        task: Task;
        openModal: (modalId: string, props?: Record<string, unknown>) => void;
    } = $props();

    const {
        clearPreviousDisplayTask,
        updateTodoistDataResources,
        addTaskActivityEntry,
        flashError,
        showPreselectedOrSkeleton,
    } = getContext<AppStateMutatorsContext>("appStateMutators");

    const { handleRefresh, confirmDisplayedTask } =
        getContext<HandlerMethodsContext>("handlerMethods");

    /**
     * Handles marking a task as done, calling the service and showing a toast.
     * @param task - The task to mark as done.
     */
    const onDone = async (task: Task): Promise<void> => {
        if (task.summoned && task.summoned !== "#") window.location.hash = String(task.summoned);
        clearPreviousDisplayTask();
        debounceState.clearDebounceTimeout();
        const preselected = showPreselectedOrSkeleton();

        const { success: doneSuccessful, taskId } = await handleTaskDone(task);

        if (doneSuccessful) {
            updateTodoistDataResources([], [taskId]);

            const newActivityEntry: TaskActivity = {
                date: DateTime.now(),
                taskId: task.id,
                contextId: task.contextId || "inbox",
                title: task.content,
                temporary: true,
            };
            addTaskActivityEntry(newActivityEntry);

            success("Task marked done.");
            void handleRefresh(); // Background sync; the display is determined from the local list
        } else {
            error("Failed to mark task done.");
            flashError();
        }

        await confirmDisplayedTask(preselected, doneSuccessful);
    };

    /**
     * Handles the final defer action, calling the service and showing a toast.
     * @param detail - The defer event detail containing the task and new time.
     * @param detail.task - The task being deferred.
     * @param detail.time - The new due time for the task.
     */
    const onDeferFinal = async (detail: { task: Task; time: DateTime }): Promise<void> => {
        const { task: deferredTask, time } = detail;

        if (deferredTask.summoned && deferredTask.summoned !== "#") {
            window.location.hash = String(deferredTask.summoned);
        }

        clearPreviousDisplayTask();
        debounceState.clearDebounceTimeout();
        const preselected = showPreselectedOrSkeleton();
        const { success: deferSuccessful, taskUpdates: deferredTaskUpdates } =
            await handleTaskDefer([[deferredTask, time]]);

        if (deferSuccessful) {
            updateTodoistDataResources(deferredTaskUpdates);
            success("Task deferred successfully.");
            void handleRefresh(); // Background sync; the display is determined from the local list
        } else {
            error("Failed to defer task.");
            flashError();
        }

        await confirmDisplayedTask(preselected, deferSuccessful);
    };
</script>

<div class="card-actions relative justify-center" class:-right-5={!task.neverDone}>
    {#if !task.neverDone}
        <button
            class="text-md btn btn-primary focus:btn-soft xs:flex relative hidden h-8 min-h-8 content-center p-4 focus:cursor-progress"
            onclick={() => onDone(task)}
            title={task.due?.string ? `repeats ${task.due.string}` : "one-time task"}
            type="button"
        >
            <Icon class="h-5 w-5 [&>path]:stroke-3" src={Check} />
            <kbd>CTRL+Enter</kbd>
        </button>
    {/if}
    <button
        class="text-md btn btn-secondary xs:flex relative hidden h-8 min-h-8 content-center p-4"
        onclick={() => openModal("defer_modal", { onDeferFinal })}
        type="button"
    >
        {#if task.due?.allDay === 1}
            <Icon class="h-5 w-5 [&>path]:stroke-3" src={CalendarIcon} />
        {:else}
            <Icon class="h-5 w-5 [&>path]:stroke-3" src={Clock} />
        {/if}
        <kbd>d</kbd>
    </button>
    {#if !task.neverDone}
        <button
            class="text-md hover:bg-accent btn btn-ghost btn-sm xs:flex relative -left-1 hidden min-h-8 w-8 content-center border-0 p-0"
            onclick={() => openModal(`calendar_modal_${task.id}`)}
            title="view task completion history"
            type="button"
        >
            <Icon class="stroke-secondary h-5 w-5 [&>path]:stroke-2" src={CalendarDateRange} />
            <kbd>h</kbd>
        </button>
    {/if}
</div>

<svelte:window
    use:shortcut={{
        trigger: [
            {
                key: "d",
                callback: () => openModal("defer_modal", { onDeferFinal }),
                modifier: false,
            },
            {
                key: "Enter",
                callback: () => {
                    void onDone(task);
                },
                modifier: "ctrl",
            },
            {
                key: "h",
                callback: () => openModal(`calendar_modal_${task.id}`),
                modifier: false,
            },
        ],
    }}
/>
