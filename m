From: moongomon <moongomon@proton.me>
Date: Thu, 24 Dec 2026 22:41:30 -0800
Subject: [PATCH RFC 2/5] tools/accounting/delaytop: check for quit while
 scanning /proc
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-delaytop-full-scan-v1-2-382b64f85d05@proton.me>
References: <20261224-delaytop-full-scan-v1-0-382b64f85d05@proton.me>
In-Reply-To: <20261224-delaytop-full-scan-v1-0-382b64f85d05@proton.me>
To: Andrew Morton <akpm@linux-foundation.org>, 
 Wang Yaxin <wang.yaxin@zte.com.cn>, Fan Yu <fan.yu9@zte.com.cn>
Cc: linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798180889; l=7456;
 i=moongomon@proton.me; s=moongomon; h=from:subject:message-id;
 bh=nmgVuVhFEIXPd6wif+DODpKGTN0NTjU4i8qAzqt5508=;
 b=HGLVyZtQohj2FbkLNc5ZtUUisYdU09ifANqys+/M6Zv6v36XRmacbVragL4/RiPZ+QvwINxkc
 g1WPYAhxVJMCSFaQk4pniEHJA0nZUkn3EeWcIKoMUF6ADaFho1nKYtC
X-Developer-Key: i=moongomon@proton.me; a=ed25519;
 pk=i7+pRzIcoe7nyAa7gS+ISDSXTIMydkvbEziZ7A9ZhlY=
X-Endpoint-Received: by B4 Relay for moongomon@proton.me/moongomon with auth_id=1976
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Scanning all visible processes can leave delaytop busy for a long
time after the user presses q. In a single-vCPU QEMU TCG guest with
5000 sleepers, a quit key queued at the first taskstats request
waited for 5052 queries and one frame of output.

Poll terminal input with a zero timeout every 128 PIDs until the first
key is pending. Count candidates before reading comm so that failed
lookups cannot postpone polling. This adds one select() per 128
candidates and avoids tying input checks to the display limit.

On q or Q outside the sort menu, close /proc and discard the
unfinished frame. Defer other keys until after displaying the
complete results. This keeps the comparison rule fixed for the
whole scan and lets q select IRQ in the default sort menu.

Skip in-scan polling on non-terminal input, single PID queries,
one-shot output and the last requested iteration. A pending key or
a blocking operation can still delay a subsequent quit.

With a pseudo-terminal and the same guest workload, the median
time from queuing a quit key to exit fell from 1228 ms to 28 ms
over five trials per build. The interrupted runs issued 127 queries,
printed no partial ranking and restored the terminal flags.

OpenAI Codex helped measure the cost of full scans, implement and
test this change, review input handling and draft this message.

Signed-off-by: moongomon <moongomon@proton.me>
---
 tools/accounting/delaytop.c | 77 +++++++++++++++++++++++++++------------------
 1 file changed, 47 insertions(+), 30 deletions(-)

diff --git a/tools/accounting/delaytop.c b/tools/accounting/delaytop.c
index 883cf8a9..b51da0be 100644
--- a/tools/accounting/delaytop.c
+++ b/tools/accounting/delaytop.c
@@ -60,6 +60,7 @@
 #define TASK_COMM_LEN	16
 #define MAX_MSG_SIZE	1024
 #define MAX_DISPLAY_TASKS	1000
+#define PIDS_PER_POLL	128
 #define MAX_BUF_LEN		256
 #define SET_TASK_STAT(task_count, field) tasks[task_count].field = stats.field
 #define BOOL_FPRINT(stream, fmt, ...) \
@@ -191,7 +192,6 @@ static struct psi_stats psi;
 static struct task_info *tasks;
 static int task_capacity;
 static int task_count;
-static int running = 1;
 static struct container_stats container_stats;
 static const struct field_desc sort_fields[] = {
 	SORT_FIELD(cpu,		c,	MODE_DEFAULT | MODE_TYPE),
@@ -808,9 +808,18 @@ static void fetch_and_fill_task_info(int pid, const char *comm)
 }
 
 static void sort_tasks(void);
+static char check_for_keypress(int timeout);
 
-static void get_task_delays(void)
+static bool quit_requested(char key)
 {
+	/* The sort menu consumes the next key, including 'q' and 'Q'. */
+	return !sort_selected && (key == 'q' || key == 'Q');
+}
+
+static char get_task_delays(bool poll_keys)
+{
+	unsigned int scanned = 0;
+	char key = 0;
 	char comm[TASK_COMM_LEN];
 	struct dirent *entry;
 	DIR *dir;
@@ -820,13 +829,13 @@ static void get_task_delays(void)
 	if (cfg.monitor_pid > 0) {
 		if (read_comm(cfg.monitor_pid, comm, sizeof(comm)) == 0)
 			fetch_and_fill_task_info(cfg.monitor_pid, comm);
-		return;
+		return 0;
 	}
 
 	dir = opendir("/proc");
 	if (!dir) {
 		fprintf(stderr, "Error opening /proc directory\n");
-		return;
+		return 0;
 	}
 
 	while ((entry = readdir(dir)) != NULL) {
@@ -835,6 +844,14 @@ static void get_task_delays(void)
 		pid = atoi(entry->d_name);
 		if (pid == 0)
 			continue;
+
+		/* Defer sort and mode changes until this ranking is complete. */
+		if (poll_keys && !key && ++scanned % PIDS_PER_POLL == 0) {
+			key = check_for_keypress(0);
+			if (quit_requested(key))
+				break;
+		}
+
 		if (read_comm(pid, comm, sizeof(comm)) != 0)
 			continue;
 
@@ -846,6 +863,7 @@ static void get_task_delays(void)
 		fetch_and_fill_task_info(pid, comm);
 	}
 	closedir(dir);
+	return key;
 }
 
 static void field_delay_max_and_ts(const struct task_info *task,
@@ -1213,21 +1231,20 @@ static void display_results(int psi_ret)
 		perror("Error writing to output");
 }
 
-/* Check for keyboard input with timeout based on cfg.delay */
-static char check_for_keypress(void)
+/* Check for keyboard input with a timeout in seconds. */
+static char check_for_keypress(int timeout)
 {
-	struct timeval tv = {cfg.delay, 0};
+	struct timeval tv = {timeout, 0};
 	fd_set readfds;
-	char ch = 0;
+	char ch;
+	int r;
 
 	FD_ZERO(&readfds);
 	FD_SET(STDIN_FILENO, &readfds);
-	int r = select(STDIN_FILENO + 1, &readfds, NULL, NULL, &tv);
+	r = select(STDIN_FILENO + 1, &readfds, NULL, NULL, &tv);
 
-	if (r > 0 && FD_ISSET(STDIN_FILENO, &readfds)) {
-		read(STDIN_FILENO, &ch, 1);
+	if (r > 0 && read(STDIN_FILENO, &ch, 1) == 1)
 		return ch;
-	}
 
 	return 0;
 }
@@ -1242,8 +1259,8 @@ static void toggle_display_mode(void)
 	cfg.display_mode = modes[cur_index];
 }
 
-/* Handle keyboard input: sorting selection, mode toggle, or quit */
-static void handle_keypress(char ch, int *running)
+/* Apply a sort selection or mode change between scans. */
+static void handle_keypress(char ch)
 {
 	const struct field_desc *field;
 
@@ -1254,7 +1271,7 @@ static void handle_keypress(char ch, int *running)
 			cfg.sort_field = field;
 
 		sort_selected = 0;
-	/* Handle mode changes or quit */
+	/* Handle mode changes */
 	} else {
 		switch (ch) {
 		case 'o':
@@ -1273,10 +1290,6 @@ static void handle_keypress(char ch, int *running)
 				}
 			}
 			break;
-		case 'q':
-		case 'Q':
-			*running = 0;
-			break;
 		default:
 			break;
 		}
@@ -1287,12 +1300,14 @@ static void handle_keypress(char ch, int *running)
 int main(int argc, char **argv)
 {
 	const struct field_desc *field;
-	int iterations = 0;
+	int remaining;
 	int psi_ret = 0;
+	bool interactive;
 	char keypress;
 
 	/* Parse command line arguments */
 	parse_args(argc, argv);
+	remaining = cfg.output_one_time ? 1 : cfg.iterations;
 
 	/* Setup netlink socket */
 	nl_sd = create_nl_socket();
@@ -1319,10 +1334,11 @@ int main(int argc, char **argv)
 	}
 
 	/* Set terminal to non-canonical mode for interaction */
+	interactive = isatty(STDIN_FILENO);
 	enable_raw_mode();
 
 	/* Main loop */
-	while (running) {
+	while (1) {
 		/* Auto-switch sort field when not matching display mode */
 		if (!(cfg.sort_field->supported_modes & cfg.display_mode)) {
 			for (field = sort_fields; field->name != NULL; field++) {
@@ -1342,7 +1358,9 @@ int main(int argc, char **argv)
 			get_container_stats();
 
 		/* Get task delays */
-		get_task_delays();
+		keypress = get_task_delays(interactive && remaining != 1);
+		if (quit_requested(keypress))
+			break;
 
 		/* Sort tasks */
 		sort_tasks();
@@ -1350,18 +1368,17 @@ int main(int argc, char **argv)
 		/* Display results to stdout or log file */
 		display_results(psi_ret);
 
-		/* Check for iterations */
-		if (cfg.iterations > 0 && ++iterations >= cfg.iterations)
-			break;
-
-		/* Exit if output_one_time is set */
-		if (cfg.output_one_time)
+		/* A zero iteration count means continuous updates. */
+		if (remaining > 0 && --remaining == 0)
 			break;
 
 		/* Keypress for interactive usage */
-		keypress = check_for_keypress();
+		if (!keypress)
+			keypress = check_for_keypress(cfg.delay);
+		if (quit_requested(keypress))
+			break;
 		if (keypress)
-			handle_keypress(keypress, &running);
+			handle_keypress(keypress);
 	}
 
 	/* Restore terminal mode */

-- 
2.43.0

