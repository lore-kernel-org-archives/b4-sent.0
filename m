From: Pavee Zheng <pavee.zheng@gmail.com>
Date: Sat, 19 Dec 2026 10:31:13 +0800
Subject: [PATCH 1/2] tracing/user_events: Hold event_mutex in
 user_seq_show()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-fix-user-events-p0-v1-1-a79b9532b6e4@gmail.com>
References: <20261219-fix-user-events-p0-v1-0-a79b9532b6e4@gmail.com>
In-Reply-To: <20261219-fix-user-events-p0-v1-0-a79b9532b6e4@gmail.com>
To: Steven Rostedt <rostedt@goodmis.org>, 
 Masami Hiramatsu <mhiramat@kernel.org>, 
 Mathieu Desnoyers <mathieu.desnoyers@efficios.com>, 
 Beau Belgrave <beaub@linux.microsoft.com>
Cc: linux-kernel@vger.kernel.org, linux-trace-kernel@vger.kernel.org, 
 Pavee Zheng <pavee.zheng@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797647480; l=1817;
 i=pavee.zheng@gmail.com; s=20261203; h=from:subject:message-id;
 bh=TmMnjPXuUyD/dPnhWGdqZL5AptAhcurWOt3XxUfwvkI=;
 b=K8jnh0ncDTZnrfRg4EnaHRC9UfdUJk3sXv66QediF0mDkB0zy3ApcWIQ3wv1qmqWdlfgcsRfm
 /NVjeTeyyhyDeXt7kFFkzWoPenhWLUWAact7VCRif7JiYZkYBDatxca
X-Developer-Key: i=pavee.zheng@gmail.com; a=ed25519;
 pk=tKWX/JHvHgKJscWsVefc3+t39eSysVDI8/ZkQl1Rlyo=
X-Endpoint-Received: by B4 Relay for pavee.zheng@gmail.com/20261203 with auth_id=1729
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

user_seq_show() walks group->register_table with hash_for_each() while
holding only group->reg_mutex. However, delayed_destroy_user_event() and
user_event_free() call destroy_user_event() holding only event_mutex to
unlink user->node with hash_del() and kfree() both EVENT_TP_NAME(user)
and user without waiting for an RCU grace period.

Reading user_events_status concurrently with non-persistent event
teardown or dynamic_events deletion can therefore hit a
slab-use-after-free or traverse a corrupted hash list.

All other insertions, removals, and lookups on group->register_table, as
well as user->status updates in user_event_reg(), already hold
event_mutex. Hold event_mutex instead of group->reg_mutex in
user_seq_show() so traversal is serialized with all modifications
without introducing lock inversion.

Fixes: 7f5a08c79df3 ("user_events: Add minimal support for trace_event into ftrace")
Cc: stable@vger.kernel.org
Signed-off-by: Pavee Zheng <pavee.zheng@gmail.com>
---
 kernel/trace/trace_events_user.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/kernel/trace/trace_events_user.c b/kernel/trace/trace_events_user.c
index c561443f7947..bb03661bb170 100644
--- a/kernel/trace/trace_events_user.c
+++ b/kernel/trace/trace_events_user.c
@@ -2832,7 +2832,7 @@ static int user_seq_show(struct seq_file *m, void *p)
 	if (!group)
 		return -EINVAL;
 
-	mutex_lock(&group->reg_mutex);
+	mutex_lock(&event_mutex);
 
 	hash_for_each(group->register_table, i, user, node) {
 		status = user->status;
@@ -2854,7 +2854,7 @@ static int user_seq_show(struct seq_file *m, void *p)
 		active++;
 	}
 
-	mutex_unlock(&group->reg_mutex);
+	mutex_unlock(&event_mutex);
 
 	seq_putc(m, '\n');
 	seq_printf(m, "Active: %d\n", active);

-- 
Git-157)

