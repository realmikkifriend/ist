<script lang="ts">
    import {
        displayTask,
        displayTaskPending,
        errorFlash,
        greyFlash,
        todoistData,
        todoistError,
    } from "../stores/stores";
    import { error as showError } from "../services/toastService";
    import NoTasks from "./NoTasks.svelte";
    import TaskDisplay from "./task/TaskDisplay.svelte";
    import TaskSkeleton from "./task/TaskSkeleton.svelte";
    import type { PromiseProp } from "../types/interface";

    let { dataPromise }: PromiseProp = $props();

    $effect(() => {
        if ($todoistError) {
            showError($todoistError);
        }
    });
</script>

{#if $errorFlash}
    <div class="bg-error error-flash pointer-events-none fixed inset-0 z-50"></div>
{/if}

{#if $greyFlash}
    <div class="bg-secondary grey-flash pointer-events-none fixed inset-0 z-50"></div>
{/if}

{#await dataPromise}
    <div class="hero">Loading...</div>
{:then}
    {#if $todoistData.tasks}
        {#if $displayTaskPending}
            <TaskSkeleton />
        {:else if $displayTask}
            {#key $displayTask.id}
                <TaskDisplay task={$displayTask} />
            {/key}
        {:else}
            <NoTasks />
        {/if}
    {:else}
        <div class="hero">No tasks, try adding some</div>
    {/if}
{:catch error}
    <div class="hero">Error loading Todoist data: {error.message}</div>
{/await}
