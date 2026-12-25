From: moongomon <moongomon@proton.me>
Date: Thu, 24 Dec 2026 22:41:31 -0800
Subject: [PATCH RFC 3/5] tools/accounting/delaytop: skip comm lookups below
 the top N
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-delaytop-full-scan-v1-3-382b64f85d05@proton.me>
References: <20261224-delaytop-full-scan-v1-0-382b64f85d05@proton.me>
In-Reply-To: <20261224-delaytop-full-scan-v1-0-382b64f85d05@proton.me>
To: Andrew Morton <akpm@linux-foundation.org>, 
 Wang Yaxin <wang.yaxin@zte.com.cn>, Fan Yu <fan.yu9@zte.com.cn>
Cc: linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798180889; l=5388;
 i=moongomon@proton.me; s=moongomon; h=from:subject:message-id;
 bh=Hw+032cf7tKVHDgG8dwA4z4x5M8zRxDewzih8/FJbHc=;
 b=cwi4V78yoogx3C6FZpnp7P+kkxxPlqGFlbS44meCEZ6zX6/tVk80mnAat8VVa6zd6hyNT8Nk5
 VhEyhWBKD97DMV8pJ7Z6BsDVcDMukiOgFSupaQREMy3ON/jDx54/c1A
X-Developer-Key: i=moongomon@proton.me; a=ed25519;
 pk=i7+pRzIcoe7nyAa7gS+ISDSXTIMydkvbEziZ7A9ZhlY=
X-Endpoint-Received: by B4 Relay for moongomon@proton.me/moongomon with auth_id=1976
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Reading /proc/PID/comm for every PID accounted for roughly half
of the time spent scanning 5000 sleepers in a single-vCPU QEMU
TCG guest. The name is needed for display but not for comparison.

After compacting a full batch, use the last retained task as a
cutoff. There are already N tasks with readable names and scores
at least that high. Query taskstats first and skip the name if the
new score is no better. The retained entries stay in place until
the next sort. A stale cutoff can cause extra reads but cannot
exclude a higher score. Ties have no guaranteed PID order.

Count a new entry only after both lookups succeed. After a lookup
failure, check names first again until the next compaction. This
avoids repeated requests for high-scoring tasks with inaccessible
names. Keep the original order for a single PID as well.

With 5052 synthetic samples and -P 20, descending or all-zero
scores needed 40 name lookups instead of 5052. Increasing scores
still needed all 5052. Results matched a full sort with injected
lookup failures. The new ordering can change which failures are
reported and which tasks are sampled as processes exit or change
names. A low-scoring PID with an unreadable name can still incur
a taskstats request without triggering the fallback.

OpenAI Codex was asked to reduce full-scan cost. It profiled the
scan, developed and reviewed the change, ran the tests and drafted
this message.

Signed-off-by: moongomon <moongomon@proton.me>
---
 tools/accounting/delaytop.c | 50 +++++++++++++++++++++++++++++++--------------
 1 file changed, 35 insertions(+), 15 deletions(-)

diff --git a/tools/accounting/delaytop.c b/tools/accounting/delaytop.c
index b51da0be..c584e70e 100644
--- a/tools/accounting/delaytop.c
+++ b/tools/accounting/delaytop.c
@@ -710,7 +710,7 @@ static int read_comm(int pid, char *comm_buf, size_t buf_size)
 	return ret;
 }
 
-static void fetch_and_fill_task_info(int pid, const char *comm)
+static bool fetch_and_fill_task_info(int pid)
 {
 	struct {
 		struct nlmsghdr n;
@@ -728,14 +728,14 @@ static void fetch_and_fill_task_info(int pid, const char *comm)
 	if (send_cmd(nl_sd, family_id, getpid(), TASKSTATS_CMD_GET,
 				 TASKSTATS_CMD_ATTR_PID, &pid, sizeof(pid)) < 0) {
 		fprintf(stderr, "Failed to send request for task stats\n");
-		return;
+		return false;
 	}
 
 	/* Receive response */
 	rc = recv(nl_sd, &resp, sizeof(resp), 0);
 	if (rc < 0 || resp.n.nlmsg_type == NLMSG_ERROR) {
 		fprintf(stderr, "Failed to receive response for task stats\n");
-		return;
+		return false;
 	}
 
 	/* Parse response */
@@ -756,9 +756,6 @@ static void fetch_and_fill_task_info(int pid, const char *comm)
 					if (task_count < task_capacity) {
 						tasks[task_count].pid = pid;
 						tasks[task_count].tgid = pid;
-						strncpy(tasks[task_count].command, comm,
-							TASK_COMM_LEN - 1);
-						tasks[task_count].command[TASK_COMM_LEN - 1] = '\0';
 						SET_TASK_STAT(task_count, cpu_count);
 						SET_TASK_STAT(task_count, cpu_delay_total);
 						SET_TASK_STAT(task_count, cpu_delay_max);
@@ -793,7 +790,7 @@ static void fetch_and_fill_task_info(int pid, const char *comm)
 						SET_TASK_STAT(task_count, irq_delay_max_ts);
 						set_mem_count(&tasks[task_count]);
 						set_mem_delay_total(&tasks[task_count]);
-						task_count++;
+						return true;
 					}
 					break;
 				}
@@ -804,7 +801,31 @@ static void fetch_and_fill_task_info(int pid, const char *comm)
 		nl_len -= NLA_ALIGN(na->nla_len);
 		na = NLA_NEXT(na);
 	}
-	return;
+	return false;
+}
+
+static int compare_tasks(const void *a, const void *b);
+
+/* A task below the cutoff is a successful sample, even if discarded. */
+static bool collect_task(int pid, const struct task_info *cutoff)
+{
+	struct task_info *task = &tasks[task_count];
+
+	if (cutoff) {
+		if (!fetch_and_fill_task_info(pid))
+			return false;
+		/* Already have N named tasks that rank at least as high. */
+		if (compare_tasks(task, cutoff) >= 0)
+			return true;
+	}
+
+	if (read_comm(pid, task->command, sizeof(task->command)))
+		return false;
+	if (!cutoff && !fetch_and_fill_task_info(pid))
+		return false;
+
+	task_count++;
+	return true;
 }
 
 static void sort_tasks(void);
@@ -818,17 +839,16 @@ static bool quit_requested(char key)
 
 static char get_task_delays(bool poll_keys)
 {
+	const struct task_info *cutoff = NULL;
 	unsigned int scanned = 0;
 	char key = 0;
-	char comm[TASK_COMM_LEN];
 	struct dirent *entry;
 	DIR *dir;
 	int pid;
 
 	task_count = 0;
 	if (cfg.monitor_pid > 0) {
-		if (read_comm(cfg.monitor_pid, comm, sizeof(comm)) == 0)
-			fetch_and_fill_task_info(cfg.monitor_pid, comm);
+		collect_task(cfg.monitor_pid, NULL);
 		return 0;
 	}
 
@@ -852,15 +872,15 @@ static char get_task_delays(bool poll_keys)
 				break;
 		}
 
-		if (read_comm(pid, comm, sizeof(comm)) != 0)
-			continue;
-
 		/* Keep the best N tasks seen so far and reuse the rest. */
 		if (task_count == task_capacity) {
 			sort_tasks();
 			task_count = cfg.max_processes;
+			cutoff = &tasks[task_count - 1];
 		}
-		fetch_and_fill_task_info(pid, comm);
+		/* On failure, check names first again until the next batch. */
+		if (!collect_task(pid, cutoff))
+			cutoff = NULL;
 	}
 	closedir(dir);
 	return key;

-- 
2.43.0

