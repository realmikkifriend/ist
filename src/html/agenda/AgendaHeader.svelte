<script lang="ts">
    import { getContext } from "svelte";
    import { DateTime } from "luxon";
    import { Icon, XCircle, Calendar, ChartBarSquare, Backward } from "svelte-hero-icons";
    import { hashStore } from "../../stores/interface";
    import { deferTasksToDay } from "../../services/taskHandlerService";
    import { success, error } from "../../services/toastService";
    import type { HandlerMethodsContext, AppStateMutatorsContext } from "../../types/methods";
    import NeverDoneIcon from "./NeverDoneIcon.svelte";
    import type { AgendaHeaderProps } from "../../types/agenda";

    let { agendaData, displayData }: AgendaHeaderProps = $props();

    let { tasks, tasksWithNoTime, todayTasks } = $derived(agendaData);
    let { title, headerGradientColor } = $derived(displayData);

    const { handleRefresh, updateDisplayedTask } =
        getContext<HandlerMethodsContext>("handlerMethods");
    const { clearPreviousDisplayTask, updateTodoistDataResources } =
        getContext<AppStateMutatorsContext>("appStateMutators");

    let isTomorrow = $derived($hashStore === "#tomorrow");

    /**
     * Defers all tasks due tomorrow to today, keeping each task's time.
     * Tasks labelled `tomorrow-always` stay on tomorrow's agenda.
     */
    async function deferAllToToday(): Promise<void> {
        const tasksToDefer = agendaData.tasksForDate.filter(
            (task) => !task.labels?.includes("tomorrow-always"),
        );
        if (tasksToDefer.length === 0) return;

        clearPreviousDisplayTask();
        const { success: deferSuccessful, taskUpdates } = await deferTasksToDay(
            tasksToDefer,
            DateTime.now().startOf("day"),
        );

        if (deferSuccessful) {
            updateTodoistDataResources(taskUpdates);
            success("Tomorrow's tasks deferred to today.");
            await handleRefresh();
            await updateDisplayedTask();
        } else {
            error("Failed to defer tomorrow's tasks.");
        }
    }

    /**
     * Combines .neverDone tasks from both tasks and tasksWithNoTime
     */
    let tasksNeverDone = $derived([
        ...tasks.filter((t) => t.neverDone),
        ...tasksWithNoTime.filter((t) => t.neverDone),
    ]);

    /**
     * Generates plaintext title for the h2 element
     */
    let h2title = $derived(
        tasksNeverDone.length > 0
            ? `${tasks.length + tasksWithNoTime.length - tasksNeverDone.length} tasks, ` +
                  `${tasksNeverDone.length} routines` +
                  `${todayTasks.length > 0 && window.location.hash === "#tomorrow" ? `,\n${todayTasks.length} tasks left over from today` : ""}`
            : `${tasks.length + tasksWithNoTime.length} tasks`,
    );

    /**
     * Switches the agenda view between "today" and "tomorrow".
     */
    function switchView(): void {
        window.location.hash = window.location.hash === "#today" ? "#tomorrow" : "#today";
    }

    /**
     * Closes the agenda by clearing the location hash.
     */
    function closeAgenda(): void {
        window.location.hash = "";
    }

    /**
     * Opens the stats view.
     */
    function openStatsView(): void {
        window.location.hash = "#stats";
    }
</script>

<div class="grid grid-cols-[1fr_auto_1fr] items-center pb-2">
    <div class="flex items-center gap-1">
        <button
            class="relative rounded-full p-1 transition-colors duration-200 hover:bg-blue-800"
            onclick={switchView}
            title="switch agenda view"
            type="button"
        >
            <Icon class="h-5 w-6" src={Calendar} />
            <kbd>a</kbd>
        </button>
        <button
            class="relative rounded-full p-1 transition-colors duration-200 hover:bg-blue-800"
            aria-label="Stats"
            onclick={openStatsView}
            title="Open stats"
            type="button"
        >
            <Icon class="h-5 w-6" src={ChartBarSquare} />
            <kbd>s</kbd>
        </button>
    </div>
    <div class="flex cursor-default flex-col items-center">
        <h1 class="text-center">{title}</h1>
        <h2 class="rounded-lg px-3 py-0.5 text-center {headerGradientColor}" title={h2title}>
            {#if tasksNeverDone.length > 0 || (todayTasks.length > 0 && window.location.hash === "#tomorrow")}
                <div class="mt-0 mb-1 flex flex-row items-center justify-center gap-1 text-xs">
                    <NeverDoneIcon slash={false} />
                    <span>{tasks.length + tasksWithNoTime.length - tasksNeverDone.length}</span>
                    {#if tasksNeverDone.length > 0}
                        <NeverDoneIcon className="ml-1" />
                        <span>{tasksNeverDone.length}</span>
                    {/if}
                    {#if todayTasks.length > 0 && window.location.hash === "#tomorrow"}
                        <span class="ml-0.5 w-2.5 text-[0.8em]">&#9888;&#65039;</span>
                        {todayTasks.length}
                    {/if}
                </div>
            {/if}
            {#if todayTasks.length > 0 && window.location.hash === "#tomorrow"}
                <div class="my-0.5 text-xs/[.5rem]">
                    {tasks.length + tasksWithNoTime.length}+{todayTasks.length}=
                </div>
                {tasks.length + tasksWithNoTime.length + todayTasks.length}
            {:else}
                {tasks.length + tasksWithNoTime.length}
            {/if}
            tasks
        </h2>
    </div>
    <div class="flex items-center justify-end gap-1">
        {#if isTomorrow}
            <button
                class="rounded-full p-1 transition-colors duration-200 hover:bg-blue-800"
                aria-label="Defer tomorrow's tasks to today"
                onclick={deferAllToToday}
                title="Defer tomorrow's tasks to today"
                type="button"
            >
                <Icon class="h-5 w-6" src={Backward} />
            </button>
        {/if}
        <button
            class="rounded-full p-1 transition-colors duration-200 hover:bg-red-700"
            onclick={closeAgenda}
            type="button"
        >
            <Icon class="h-5 w-6" src={XCircle} />
        </button>
    </div>
</div>
