From: Binoy Ravindran <binoy@vt.edu>
Date: Sat, 05 Dec 2026 13:08:49 -0500
Subject: [PATCH v5 2/4] livepatch: Retry klp_synchronize_transition() if it
 fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261205-klp-series-v3-v5-2-3d60c8ea9316@vt.edu>
References: <20261205-klp-series-v3-v5-0-3d60c8ea9316@vt.edu>
In-Reply-To: <20261205-klp-series-v3-v5-0-3d60c8ea9316@vt.edu>
To: "Paul E. McKenney" <paulmck@kernel.org>, 
 Frederic Weisbecker <frederic@kernel.org>, 
 Neeraj Upadhyay <neeraj.upadhyay@kernel.org>, 
 Joel Fernandes <joelagnelf@nvidia.com>, 
 Josh Triplett <josh@joshtriplett.org>, Boqun Feng <boqun@kernel.org>, 
 Uladzislau Rezki <urezki@gmail.com>, Steven Rostedt <rostedt@goodmis.org>, 
 Mathieu Desnoyers <mathieu.desnoyers@efficios.com>, 
 Lai Jiangshan <jiangshanlai@gmail.com>, Zqiang <qiang.zhang@linux.dev>, 
 Josh Poimboeuf <jpoimboe@kernel.org>, Miroslav Benes <mbenes@suse.cz>, 
 Petr Mladek <pmladek@suse.com>, Joe Lawrence <joe.lawrence@redhat.com>, 
 Song Liu <song@kernel.org>, Ingo Molnar <mingo@kernel.org>, 
 Jiri Kosina <jikos@kernel.org>, Ingo Molnar <mingo@redhat.com>, 
 Peter Zijlstra <peterz@infradead.org>, Juri Lelli <juri.lelli@redhat.com>, 
 Vincent Guittot <vincent.guittot@linaro.org>, 
 Dietmar Eggemann <dietmar.eggemann@arm.com>, 
 Ben Segall <bsegall@google.com>, Mel Gorman <mgorman@suse.de>, 
 Valentin Schneider <vschneid@redhat.com>, 
 K Prateek Nayak <kprateek.nayak@amd.com>
Cc: rcu@vger.kernel.org, linux-kernel@vger.kernel.org, 
 live-patching@vger.kernel.org, Yafang Shao <laoar.shao@gmail.com>, 
 Jaidev Shastri <jaidevshastri@vt.edu>, Binoy Ravindran <binoy@vt.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796494155; l=1490;
 i=binoy@vt.edu; s=20261123; h=from:subject:message-id;
 bh=NHnhoqu3pvbfAPAmNIb4/cO6IvGrSFIiTbm1/DrqJDk=;
 b=gciIaYqsJ1RDG9MiJ5/H7UXk03xrWJ8tsKDdgsafVuYer4LIjo/gpBbK7q6gPku/JJfhEP0/x
 t7Wfny6RxpODGhbHbLTEj1HaZVins9xZ6csSZIXwiSi7jgCfaVPVAy0
X-Developer-Key: i=binoy@vt.edu; a=ed25519;
 pk=4cNdKPHP0InmhK/9bb7Tm2ZMUXUvLGfw1pmVt5b98fA=
X-Endpoint-Received: by B4 Relay for binoy@vt.edu/20261123 with auth_id=1622
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

schedule_on_each_cpu() returns -ENOMEM when it cannot allocate its work
items, before it queues any of them. klp_synchronize_transition() ignores
the error, so it can return without waiting. The transition relies on the
wait in several places, including the two that the following patches add
before func->transition is set and before the transition completes.

Retry until the wait succeeds. The callers can sleep, since
schedule_on_each_cpu() itself sleeps.

Assisted-by: Claude:claude-opus-5-5
Signed-off-by: Binoy Ravindran <binoy@vt.edu>
---
 kernel/livepatch/transition.c | 9 ++++++++-
 1 file changed, 8 insertions(+), 1 deletion(-)

diff --git a/kernel/livepatch/transition.c b/kernel/livepatch/transition.c
index 2351a19ac2a9e..33095e888e10c 100644
--- a/kernel/livepatch/transition.c
+++ b/kernel/livepatch/transition.c
@@ -10,6 +10,7 @@
 #include <linux/cpu.h>
 #include <linux/stacktrace.h>
 #include <linux/static_call.h>
+#include <linux/delay.h>
 #include "core.h"
 #include "patch.h"
 #include "transition.h"
@@ -71,7 +72,13 @@ static void klp_sync(struct work_struct *work)
  */
 static void klp_synchronize_transition(void)
 {
-	schedule_on_each_cpu(klp_sync);
+	/*
+	 * schedule_on_each_cpu() fails only when it cannot allocate its work
+	 * items, before it queues any of them.  The callers rely on the wait,
+	 * so retry until it succeeds.
+	 */
+	while (schedule_on_each_cpu(klp_sync))
+		msleep(20);
 }
 
 /*

-- 
2.39.5

