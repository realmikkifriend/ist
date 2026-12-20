# Ist behavior spec (non-executable BDD)
#
# This file reconciles desired behavior with ACTUAL app behavior (Phase 4.2,
# 2026-09-30). Where actual behavior deviates from an ideal, it is documented
# as-is and flagged with a `TODO:` gap. Scenarios covered by the Playwright
# e2e suite carry a `# e2e: <spec> › "<test name>"` mapping comment;
# `TODO (e2e):` marks scenarios 4.3 should add specs for.

Feature: Auth & Onboarding

  As a user, I want to sign in to my Todoist account
  So that the app can show my tasks.

  Scenario: Unauthenticated user sees the landing page
    # e2e: landing.spec.ts › "renders the hero heading and the Todoist entry point"
    GIVEN the app is loaded with no stored Todoist access token
    WHEN the app initializes
    THEN the landing page is displayed with a "Continue with Todoist" button.

  Scenario: The Todoist Client ID is not configured
    GIVEN the app is loaded with no stored Todoist access token
    AND the TODOIST_CLIENT_ID environment value is missing
    WHEN the landing page is displayed
    THEN the entry point is a disabled button labeled "Todoist Client ID not configured".

  Scenario: Full login flow displays the first due task
    # e2e: auth.spec.ts › "full login flow displays the first due task"
    GIVEN the app is loaded with no stored Todoist access token
    WHEN the user clicks "Continue with Todoist"
    AND the OAuth code is exchanged for an access token
    THEN the access token is stored
    AND the app mounts and displays the current first-due task.

  Scenario: Token exchange fails
    # e2e: auth.spec.ts › "silent token exchange failure leaves the user on the Authenticating screen"
    GIVEN the app received an OAuth callback with a valid code
    AND the token exchange request fails
    THEN the failure is logged to the console only
    AND the user remains on the "Authenticating..." screen.
    TODO: surface a visible error with a retry path instead of a silent console error.

  Scenario: Log out
    # e2e: state-persistence.spec.ts › "logging out resets all persisted state to the landing page"
    GIVEN the user is signed in
    WHEN the user clicks "Log Out" in the sidebar
    THEN all persisted app state is reset, including both access tokens
    AND the landing page is displayed.

Feature: Task Display

  As a user, I want to see the most important task I can work on now
  So that I am not juggling my whole list.

  Scenario: App loads and displays the first-due task
    # e2e: auth.spec.ts › "full login flow displays the first due task"
    GIVEN the app is loaded and data refreshes on startup
    WHEN the app initializes
    THEN the current first-due task is displayed.

  Scenario: Display "no tasks" component when no tasks are due
    # e2e: task-display.spec.ts › "shows NoTasks when nothing is due"
    GIVEN there are tasks but none are due
    WHEN the app loads
    THEN the NoTasks component is displayed with Today and Tomorrow agenda buttons.

  Scenario: Display "no tasks" state when the account has no tasks at all
    # e2e: task-display.spec.ts › "shows NoTasks when nothing is due" (also covers the zero-task account: same NoTasks view)
    GIVEN the account has zero tasks
    WHEN the app loads
    THEN the NoTasks component is displayed with Today and Tomorrow agenda buttons
    AND the "No tasks, try adding some" placeholder is not displayed because the task list is an empty (truthy) array.
    TODO: decide the intended zero-task state; the "No tasks, try adding some" branch in AppView is dead code.

  Scenario: Due task ordering
    # e2e: task-display.spec.ts › "sorts due tasks by context, then priority, then due date"
    GIVEN there are multiple due tasks
    WHEN the app determines the first-due task
    THEN tasks are ordered by context order (tasks without a context first), then priority (highest first), then due date (earliest first).

  Scenario: Refresh data
    # e2e: task-refresh.spec.ts › "keeps the displayed task while the 2 s display debounce is active" (r key)
    GIVEN the app is loaded and signed in
    WHEN the user clicks the refresh button or presses r
    THEN the Todoist data is refetched
    AND a "Todoist data updated!" success toast is shown.
    AND data is also refreshed automatically every 5 minutes.

  Scenario: Overdue tasks are auto-deferred to today
    # e2e: task-display.spec.ts › "auto-defers overdue tasks to today on refresh"
    GIVEN there are tasks whose due date is before today
    WHEN the data refreshes
    THEN those tasks are deferred to today, keeping the original time-of-day when the due string defines one
    AND a subsequent refresh does not defer them again.

  Scenario: A refresh happens while the display debounce is active
    # e2e: task-refresh.spec.ts › "keeps the displayed task while the 2 s display debounce is active"
    GIVEN a task is displayed
    AND less than 2 seconds have passed since the last display update
    WHEN new data arrives
    THEN the currently displayed task is kept unchanged.

  Scenario: A refresh does not re-enrich an unchanged displayed task
    # e2e: task-refresh.spec.ts › "keeps an unchanged displayed task's Dynalist checklist without refetching"
    # unit: first-task-service.test.ts › "reuses the previous task when the first-due task is unchanged"
    GIVEN a task is displayed
    WHEN a refresh (button, r key, or the 5-minute auto-refresh) fetches new data
    AND the first-due task is unchanged
    THEN the displayed task is kept as-is without re-enrichment
    AND its comments, activity history and Dynalist widgets are not reloaded.
    TODO: the task's scalar fields (content, due date, ...) go stale until the first-due task changes.

  Scenario: The first-due task changes while the user is on another task
    # e2e: task-refresh.spec.ts › "keeps the displayed task while the 2 s display debounce is active" (ends with the toast click)
    GIVEN a task is displayed
    AND it was not summoned from the agenda
    AND the agenda is not open
    WHEN a refresh surfaces a different first-due task
    THEN a "New first-due task! Click to update..." info toast is shown
    AND clicking the toast displays the new task.
    AND the toast is only shown when no context is selected, or the previous task belongs to the selected context.

  Scenario: The displayed task has comments
    GIVEN the displayed task has comments
    WHEN the task is displayed (on a wide screen)
    THEN the comments are rendered below the task card as markdown
    AND while loading a "Loading comments..." indicator is shown
    AND on failure an "Error loading comments" message is shown.

  Scenario: The displayed task is a routine that has never been done
    GIVEN the displayed task has never been completed
    WHEN the task card is displayed
    THEN the done button and the history button are hidden.

  Scenario: Data loading fails
    # e2e: task-refresh.spec.ts › "shows NoTasks and an error toast when the initial refresh fails"
    # e2e: task-refresh.spec.ts › "keeps the displayed task and shows an error toast when a refresh fails"
    GIVEN a data refresh fails (initial or subsequent)
    WHEN the app initializes (or the user refreshes)
    THEN an error toast with the API error message is shown
    AND on an initial failure the NoTasks component is displayed
    AND on a subsequent failure the displayed task is unchanged.
    TODO: the "Error loading Todoist data: {message}" screen is dead code because handleRefresh routes errors to the todoistError store instead of rejecting.

Feature: Contexts

  As a user, I want to filter my due tasks by context
  So that I can focus on one area at a time.

  Scenario: The context sidebar lists contexts with due counts
    # e2e: contexts.spec.ts › "the sidebar opens and closes with the c key"
    # e2e: contexts.spec.ts › "the escape key closes the open sidebar"
    GIVEN the app is loaded and due tasks exist
    WHEN the user opens the sidebar (c key or the sidebar button)
    THEN each non-inbox context is listed with its due-task count and priority breakdown
    AND a context is disabled when it has no due tasks or when a different context is selected.
    AND the sidebar closes with c or Escape (opening the agenda with a closes it too).

  Scenario: Filter displayed tasks by selected context
    # e2e: contexts.spec.ts › "context filter turns on and off (re-click or x key)"
    GIVEN there are tasks due in multiple contexts
    WHEN the user selects a context in the sidebar
    THEN the first due task of that context is displayed.

  Scenario: The user can clear the selected context
    # e2e: contexts.spec.ts › "context filter turns on and off (re-click or x key)"
    GIVEN a context has been selected
    WHEN the user de-selects the context (clicking the selected context, or pressing x)
    THEN the selection is cleared
    AND the general first-due task is displayed immediately (the change is user-initiated, so no toast is shown).

  Scenario: The selected context has no due tasks left
    # e2e: contexts.spec.ts › "auto-unselects a selected context when it has no due tasks left"
    GIVEN a context has been selected
    WHEN no due tasks remain in that context
    THEN the selected context is un-set
    AND the general due tasks are displayed.

  Scenario: Reorder contexts
    # e2e: contexts.spec.ts › "drag reordering contexts syncs the new order and re-evaluates the task"
    GIVEN the user has dragged a context to a new position in the sidebar
    WHEN the drag is finalized
    THEN the new order is saved to Todoist (project_reorder)
    AND a "Contexts reordered successfully!" toast is shown
    AND the displayed task is re-evaluated under the new order.

  Scenario: Task search
    # e2e: task-search.spec.ts › "task search finds non-due tasks and summons the pick"
    # e2e: task-search.spec.ts › "summoning from search switches an open agenda or stats view to the main view"
    GIVEN the user opens the task search modal (/)
    WHEN the user types a search term
    THEN tasks from the full task list (not just due tasks) matching the term are listed
    AND pressing Enter or clicking a result summons that task and closes the modal
    AND summoning switches to the main view, closing an open agenda or stats view
    AND "No results..." is shown when nothing matches.

  Scenario: Context badge
    GIVEN a task is displayed and the agenda is not open
    WHEN the main view is rendered
    THEN a context badge shows the selected context, or the displayed task's context when none is selected.

Feature: Done / Defer

  As a user, I want to complete or reschedule the displayed task
  So that the app can move on to what is next.

  Scenario: Completing or deferring instantly shows the pre-selected next due task
    # e2e: done-defer.spec.ts › "done and defer advance to the next due task" (done via the Ctrl+Enter shortcut)
    # e2e: done-defer-transition.spec.ts › "done shows the pre-selected next task instantly, without a skeleton"
    # e2e: done-defer-transition.spec.ts › "the skeleton is shown when the next task was not pre-computed"
    # e2e: done-defer-transition.spec.ts › "a server-confirmed next task that differs flashes grey and substitutes"
    GIVEN a task is displayed
    AND the next due task is pre-computed (enriched) alongside the displayed task
    WHEN the task is marked done (CTRL+Enter keyboard shortcut or button) or deferred (d key or button)
    THEN the pre-selected next due task is displayed instantly (no skeleton flash)
    AND a loading skeleton is shown only when no next due task was pre-computed (e.g. the done/deferred task was the last known one, while the API calls may reveal more)
    AND the task is removed from the local list once the action succeeds
    AND if the server-confirmed next due task differs from the pre-selected one, the screen flashes grey and the correct task is substituted
    AND the data is refreshed in the background without delaying the display.

  Scenario: The defer modal offers time and calendar picking
    # e2e: defer-modal.spec.ts › "timed tasks start on the time tab; number keys and arrow keys work"
    # e2e: defer-modal.spec.ts › "all-day tasks start on the calendar tab"
    GIVEN the user opens the defer modal (d)
    WHEN the modal is displayed
    THEN it shows Time and Calendar tabs (switchable with the arrow keys), with the Time tab active initially for timed tasks
    AND the Time tab offers quick options such as "tomorrow"
    AND the quick options can be picked with the number keys (1–9, then SHIFT+… for the rest).

  Scenario: Deferring a timed or recurring task keeps its time-of-day
    # e2e: defer-modal.spec.ts › "calendar tab: deferring to a specific date keeps the time of day"
    # e2e: defer-modal.spec.ts › "calendar tab: deferring an all-day task to a specific date defers without a time"
    GIVEN the displayed task has a due string that defines a time
    WHEN the user defers it to a specific date
    THEN the new due datetime keeps the original time-of-day.

  Scenario: Completing a recurring task re-defers it first
    # e2e: done-defer.spec.ts › "marking a recurring task done re-defers it to today and closes it"
    GIVEN the displayed task is due to repeat
    WHEN the user marks it done
    THEN the task is first re-deferred to today, keeping the time from its current due string when one can be parsed
    AND it is then marked done in Todoist
    AND a temporary activity entry is added for today.
    TODO: after an overdue auto-defer rewrites the local due string to a date ("yyyy-MM-dd"), the re-defer has no time to keep and lands on midnight, silently losing the recurring time.

  Scenario: Done or defer fails
    # e2e: done-defer.spec.ts › "marking done fails: error toast, displayed task unchanged"
    # e2e: defer-modal.spec.ts › "deferring fails: error toast, displayed task unchanged"
    # e2e: done-defer-transition.spec.ts › "done failure flashes red, then the first due task is recalculated and displayed"
    GIVEN the displayed task is done or deferred
    WHEN the corresponding Todoist API call fails
    THEN an error toast is shown ("Failed to mark task done." / "Failed to defer task.")
    AND the screen flashes red
    AND the first due task is recalculated and displayed automatically.

  Scenario: The displayed task was summoned from the agenda
    GIVEN a task was summoned while an agenda hash was open
    WHEN the task is done or deferred
    THEN the window hash is restored to the agenda it was summoned from.

Feature: Agenda

  As a user, I want to see my day and tomorrow laid out
  So that I can pull any task forward.

  Scenario: Summoning a task from the agenda closes the agenda and displays the task
    # e2e: agenda.spec.ts › "summoning a task from the agenda closes it and displays the task"
    GIVEN the agenda view is open
    WHEN the user clicks the time button of a specific task
    THEN the agenda view closes
    AND the summoned task is displayed.
    AND summoning an already-displayed task does nothing.

  Scenario: Switch agenda views
    # e2e: agenda.spec.ts › "the a key, NoTasks, and close button switch agenda views"
    GIVEN the app is loaded
    WHEN the user presses a
    THEN the agenda cycles between today, tomorrow, and closed
    AND the agenda can also be opened from the sidebar or the NoTasks page and closed with its close button.

  Scenario: The agenda header summarizes the day
    # e2e: agenda-header.spec.ts › "agenda header splits the day's tasks from routines"
    # e2e: agenda-header.spec.ts › "agenda header warns about tasks left over from today (tomorrow view)"
    GIVEN an agenda view is open
    WHEN the agenda header is rendered
    THEN it shows the total task count split into normal tasks and routines (never-done tasks)
    AND on the tomorrow view it also warns about tasks left over from today.

  Scenario: The agenda body lists the day
    # e2e: agenda.spec.ts › "the agenda body lists all-day tasks above the hour grid, with a 4+ overflow"
    GIVEN an agenda view is open
    WHEN the agenda is rendered
    THEN tasks without a time are listed at the top
    AND tasks with a time are grouped in an hour grid (7:00 to 21:00 at minimum).

  Scenario: Schedule a task from the agenda
    # e2e: agenda.spec.ts › "scheduling from the agenda defers the task to the picked time"
    GIVEN the agenda view is open
    WHEN the user clicks the schedule control of a task
    THEN a schedule modal opens for a specific date and time
    AND confirming defers the task and shows "Task scheduled successfully."

  Scenario: Defer tomorrow's tasks to today
    # e2e: agenda-header.spec.ts › "deferring tomorrow to today moves all of tomorrow's tasks to today"
    GIVEN the tomorrow agenda view is open
    WHEN the user clicks the defer-to-today button in the agenda header
    THEN every task due tomorrow is deferred to today, including routines
    AND tasks with the tag 'tomorrow-always' are ignored
    AND each task keeps its time of day (timed tasks stay timed, all-day tasks stay all-day)
    AND the success toast "Tomorrow's tasks deferred to today." is shown
    AND the button is present only in the tomorrow view.

  Scenario: The displayed task is highlighted in the agenda
    # e2e: agenda.spec.ts › "the displayed task is highlighted in the agenda"
    # e2e: agenda.spec.ts › "the displayed all-day task is highlighted in the agenda"
    GIVEN a task is currently displayed
    WHEN the agenda view is open
    THEN the displayed task is marked with a highlight and an inbox icon.

Feature: Dynalist

  As a user, I want Dynalist links in task comments to become interactive
  So that I can work through linked documents from Ist.

  Scenario: A Dynalist URL appears in a comment without a stored token
    # e2e: dynalist.spec.ts › "auth request with a valid token stores it and renders the document"
    GIVEN the displayed task has a comment starting with https://dynalist.io/d/
    AND no Dynalist access token is stored
    WHEN the comments are rendered
    THEN a Dynalist access token request form is shown
    AND the comment itself shows "Dynalist URL detected but no access code stored."

  Scenario: Store a Dynalist access token
    # e2e: dynalist.spec.ts › "auth request with a valid token stores it and renders the document"
    # e2e: dynalist.spec.ts › "auth request with an invalid token shows an inline error"
    GIVEN the Dynalist token request form is shown
    WHEN the user submits a token
    AND the token validates against the Dynalist API
    THEN the token is stored and a "Dynalist access token set!" toast is shown
    AND the comment re-renders with the interactive Dynalist content
    AND an invalid token shows an inline "Invalid token" message instead.

  Scenario: Load and render a Dynalist document
    GIVEN a valid Dynalist token is stored
    AND a comment contains a Dynalist URL
    WHEN the comments are rendered
    THEN the document is fetched and rendered according to its detected type
    AND the type can be switched with the type menu (read, checklist, count, rotating, cross off, tracking)
    AND on fetch failure an error toast and inline error message are shown.
    # e2e: dynalist.spec.ts › "type menu switches the rendered view" (read detection + type menu);
    # e2e: count / cross-off / tracking detection covered by their widget specs

  Scenario: Checklist
    # e2e: dynalist.spec.ts › "dynalist URL in a comment renders an interactive checklist"
    GIVEN a Dynalist document is rendered as a checklist
    WHEN the user clicks "Next item" (z / Enter)
    THEN the next checklist item is shown with a strike animation
    AND a progress bar and counter track the position
    AND "End of list!" is shown at the end with a reset button.
    TODO: checklist progress is local to the app and is not written back to Dynalist.

  Scenario: Count
    # e2e: dynalist-widgets.spec.ts › "count widget writes the updated count note"
    GIVEN a Dynalist document is rendered as a counter
    WHEN the user clicks +1 or -1
    THEN the current count is updated in the Dynalist document
    AND an "Updated count!" toast is shown.

  Scenario: Cross off
    # e2e: dynalist-widgets.spec.ts › "cross-off checks the item in Dynalist and removes it from the local list"
    GIVEN a Dynalist document is rendered as a cross-off list
    WHEN the user clicks the cross-off button (z / Enter)
    THEN the first item is marked checked in the Dynalist document
    AND it is removed from the local list with a remaining-count indicator
    AND a "Removed from list in Dynalist!" toast is shown.

  Scenario: Tracking
    # e2e: dynalist-widgets.spec.ts › "tracking adds and removes today's date, shown in the calendar modal"
    GIVEN a Dynalist document is rendered as a tracker
    WHEN the user clicks the tracking button
    THEN today's date is added to (or removed from) the document's tracked dates
    AND a calendar modal can show the tracked dates.

  Scenario: Cycle comment focus
    # e2e: dynalist.spec.ts › "the z key cycles focus across the comment focus targets"
    GIVEN the displayed task has focusable comment content
    WHEN the user presses z
    THEN focus moves to the next comment focus target, wrapping around.

Feature: Activity & History

  As a user, I want to see what I have completed
  So that I can keep a daily goal and review a task's history.

  Scenario: Daily goal
    # e2e: activity-history.spec.ts › "daily goal pill shows today's completions with a lime overflow"
    GIVEN the app is loaded and signed in
    WHEN the sidebar is rendered
    THEN a daily goal pill shows today's completions against the user's daily goal
    AND completions are segmented by context color, with an overflow segment when the goal is exceeded.

  Scenario: Clicking the daily goal pill reloads today's activity
    # e2e: activity-history.spec.ts › "a temporary activity entry is added on done and survives a reload"
    GIVEN the app is loaded and signed in
    WHEN the user clicks the daily goal pill
    THEN today's activity is reloaded from the API
    AND temporary entries are reconciled: a confirmed log replaces its temporary twin, and an unconfirmed temporary entry is kept (not lost).

  Scenario: Completing a task updates today's activity immediately
    # e2e: activity-history.spec.ts › "a temporary activity entry is added on done and survives a reload"
    GIVEN the user marks a task done
    WHEN the completion succeeds
    THEN a temporary activity entry for that task is added to today's activity.

  Scenario: Task completion history
    # e2e: activity-history.spec.ts › "task history calendar shows completion dates and disables future days"
    GIVEN the displayed task has been completed before
    WHEN the user presses h or clicks the history button
    THEN a calendar modal shows the task's completion dates (last 3 months), with future dates disabled.

Feature: Stats

  As a user, I want to see statistics about my task completion history
  So that I can review my patterns and spot tasks I have been neglecting.

  Scenario: The stats view opens from the sidebar
    # e2e: stats.spec.ts › "the stats view opens, toggles, navigates, and closes"
    GIVEN the app is loaded and signed in
    WHEN the user opens the sidebar and clicks the stats button
    THEN the URL hash becomes #stats
    AND the stats view is displayed in place of the task display
    AND the sidebar drawer button is hidden while the stats view is open.

  Scenario: The s key toggles the stats view
    # e2e: stats.spec.ts › "the stats view opens, toggles, navigates, and closes"
    GIVEN the app is loaded and signed in
    WHEN the user presses s
    THEN the URL hash becomes #stats
    AND the stats view is displayed in place of the task display
    WHEN the user presses s again
    THEN the stats view is closed
    AND the task view is displayed.

  Scenario: The stats view appears on a page load with a #stats hash
    # e2e: stats.spec.ts › "the stats view opens, toggles, navigates, and closes"
    GIVEN the app is loaded with the #stats URL hash
    WHEN the app initializes
    THEN the stats view is displayed.

  Scenario: Closing the stats view restores the task view
    # e2e: stats.spec.ts › "the stats view opens, toggles, navigates, and closes"
    GIVEN the stats view is open
    WHEN the user clicks the stats close button
    THEN the URL hash is cleared
    AND the task view is displayed
    AND the agenda views (#today and #tomorrow) continue to open and close as before.

  Scenario: The stats view retrieves several weeks of completion history
    # e2e: stats.spec.ts › "completion history is fetched, stored, displayed, and reused after reload"
    GIVEN the stats view has never been opened
    WHEN the stats view is opened
    THEN the last four weeks of task completions are retrieved from the activity API
    AND the retrieved history is saved to the persisted activity store
    AND a record of the fetched window (oldest and newest date) is stored.

  Scenario: Stored history is used before retrieving
    # e2e: stats.spec.ts › "completion history is fetched, stored, displayed, and reused after reload"
    GIVEN the stats history window has already been retrieved and stored
    WHEN the stats view is opened again or the app is reloaded
    THEN the stored history is displayed without retrieving the already-covered range.

  Scenario: The retrieve-more button extends the history window
    # e2e: stats.spec.ts › "the retrieve-more button extends the window with only the missing chunk"
    GIVEN the stats view is open with a stored history window
    WHEN the user clicks the retrieve-more button
    THEN two more weeks of history are retrieved, limited to the not-yet-covered range
    AND the stored history window is extended
    AND the chart displays the additional history.

  Scenario: The completion chart stacks completions per day by context
    # e2e: stats.spec.ts › "completion history is fetched, stored, displayed, and reused after reload"
    GIVEN completion history is displayed in the stats view
    WHEN the chart is rendered
    THEN it shows one bar per day of the fetched window
    AND each bar is stacked in segments colored by the contexts of the completed tasks.

  Scenario: The longest-idle list ranks tasks by their last completion
    # e2e: stats.spec.ts › "the longest-idle list ranks tasks by days since their last completion"
    # e2e: stats.spec.ts › "the longest-idle list is limited to the three longest-idle entries"
    GIVEN completion history is displayed in the stats view
    WHEN the list is rendered
    THEN tasks with no completion in the retrieved window are listed first, each labeled with the window size and a plus sign
    AND the remaining tasks are listed in descending order of days since their last completion
    AND the list is limited to the three longest-idle tasks
    AND tasks with the never-mark-done label are excluded from the list.

  Scenario: The longest-idle labels track the retrieved window
    # e2e: stats.spec.ts › "out-of-window labels track the retrieved window after load more"
    GIVEN the longest-idle list shows tasks with no completion labeled by the window size
    WHEN the user retrieves more history
    THEN those tasks are relabeled with the larger window size
    AND tasks whose last completion now falls inside the window are listed with exact day counts.

Feature: State Persistence

  As a user, I want my app state to survive a reload
  So that I do not lose my place.

  Scenario: State persists across reloads
    # e2e: state-persistence.spec.ts › "selected context and displayed task persist across reload"
    GIVEN the app has been used
    WHEN the app is reloaded
    THEN the Todoist data, activity, selected context, and both access tokens are restored from localStorage
    AND the displayed task is re-derived as the first-due task of the restored data (of the selected context when one is selected)
    AND transient state (previous task, error, toasts, hash) starts fresh.

  Scenario: App loads with a persisted token
    # e2e: live.todoist.spec.ts › "renders real data from api.todoist.com"
    GIVEN a valid Todoist access token is stored
    WHEN the app is loaded
    THEN the app is authenticated and renders data from api.todoist.com without showing the landing page or an error.

  Scenario: A summoned task is cleared on a reload
    # e2e: state-persistence.spec.ts › "a persisted summoned task is cleared on reload, taking the normal load path"
    GIVEN a task was summoned and the app is reloaded
    WHEN the app initializes
    THEN the persisted summoned task is cleared and the normal load path runs
    AND the initial data refresh happens
    AND the displayed task is re-derived as the first-due task of the refreshed data (or the NoTasks state when nothing is due).

Feature: Keyboard Shortcuts

  As a user, I want keyboard shortcuts for app-wide controls
  So that I can work without reaching for the mouse.

  (Shortcuts that belong to a specific area — a, c, /, x, r, d, Ctrl+Enter,
  h, z, the defer tab arrow keys, and the time-tab number keys — are
  documented in the feature they belong to.)

  Scenario: Toggle the keyboard shortcut labels
    # e2e: keyboard-shortcuts.spec.ts › "the ? key toggles the keyboard shortcut labels"
    GIVEN the app is loaded and signed in
    WHEN the user presses ?
    THEN the keyboard shortcut labels are shown over the controls
    AND pressing ? again hides them.

  Scenario: Close an open modal or the sidebar
    # e2e: keyboard-shortcuts.spec.ts › "Escape closes the defer and task-search modals"
    # e2e: contexts.spec.ts › "the escape key closes the open sidebar"
    GIVEN a modal (the defer modal or task search) or the sidebar is open
    WHEN the user presses Escape
    THEN the open layer is closed
    AND the underlying view is unchanged.

  Scenario: Navigate months in the calendar modal
    # e2e: keyboard-shortcuts.spec.ts › "the arrow keys change the month in the calendar modal"
    GIVEN the calendar modal is open (task history)
    WHEN the user presses ArrowUp or ArrowDown
    THEN the displayed month changes, staying within the modal's allowed range.
