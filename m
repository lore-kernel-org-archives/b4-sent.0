From: Pavee Zheng <pavee.zheng@gmail.com>
Date: Tue, 22 Dec 2026 22:54:57 +0800
Subject: [PATCH] tracing: Fix trigger_data leak on enable_event trigger
 failure
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-fix-trace-enable-trigger-leak-v1-1-09060c5bc0a8@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQrCMBBG4auUWTtgxlDEq4iLafobR0uUpIpQe
 ndHXX6L9xZqqIZGh26hipc1uxdH2HSULloy2EY3yVb6ICJ8tjfPVRMYRYcJDssZlSfojVMMonE
 3auz35I9HhQe///H0d3sOV6T5O6V1/QB0unrigQAAAA==
X-Change-ID: 20261222-fix-trace-enable-trigger-leak-c412a43da468
To: Steven Rostedt <rostedt@goodmis.org>, 
 Masami Hiramatsu <mhiramat@kernel.org>
Cc: Mathieu Desnoyers <mathieu.desnoyers@efficios.com>, 
 linux-kernel@vger.kernel.org, linux-trace-kernel@vger.kernel.org, 
 Pavee Zheng <pavee.zheng@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797951298; l=3919;
 i=pavee.zheng@gmail.com; s=20261203; h=from:subject:message-id;
 bh=xr41SjyP5UHkNl2bbIRfgEnYba058dryWB5Xa616BTo=;
 b=yhjkcWQ00+tpFj196uqHLu/G/5GFWbOrmxFCxtN1Fn3Gpzc3yOr0cbGbaOsp2URkJXzOj7c/e
 ZxR6ApM21v6Bx+vJqoqdQM1EQheQva5Ti3r2Radv87+WH4LM2GAl8eO
X-Developer-Key: i=pavee.zheng@gmail.com; a=ed25519;
 pk=tKWX/JHvHgKJscWsVefc3+t39eSysVDI8/ZkQl1Rlyo=
X-Endpoint-Received: by B4 Relay for pavee.zheng@gmail.com/20261203 with auth_id=1729
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

event_enable_trigger_parse() holds a reference on trigger_data across
registration, and event_enable_register_trigger() takes another one via
cmd_ops->init(). If enabling the triggering event then fails, the
register function unlinks the trigger but keeps its reference, while
the error path in event_enable_trigger_parse() drops only its own, so
trigger_data is leaked. The disable_event, enable_hist and disable_hist
triggers are affected in the same way.

For example, with an fprobe event whose target module is gone, each
failing write leaks a trigger_data:

  cd /sys/kernel/tracing
  modprobe trace-events-sample
  echo 'f:fprobes/testfp sample_timer_cb' >> dynamic_events
  rmmod trace-events-sample
  echo 'enable_event:sched:sched_switch' > events/fprobes/testfp/trigger

kmemleak reports:

  unreferenced object 0xffff000003b9db00 (size 128):
    backtrace (crc bd4ef4cc):
      __kmalloc_cache_noprof+0x124/0x244
      trigger_data_alloc+0x54/0x1bc
      event_enable_trigger_parse+0x2ac/0x4d4
      trigger_process_regex+0x18c/0x1dc
      event_trigger_write+0x88/0xec

On this error path the trigger is not on the trigger list, so nothing
else references trigger_data. Free it unconditionally with
trigger_data_free(), as event_trigger_parse() does.

Fixes: 15cc78644d00 ("tracing: Fix possible double free in event_enable_trigger_func()")
Cc: stable@vger.kernel.org
Signed-off-by: Pavee Zheng <pavee.zheng@gmail.com>
---
The issue was found and the changelog edited with an AI coding
assistant; the fix was made and verified manually.

Based on trace/for-next, which includes commit df45ede8c0d6
("tracing/trigger: Roll back trigger-mode refs on register failure").
Without that commit, only the first failing write to a trigger file
leaks, as later writes take the tm_ref fast path (by code inspection).
This patch does not depend on it.

Tested on arm64 and x86_64 QEMU (gcc 12.2.0) with KASAN, PROVE_LOCKING
and DEBUG_KMEMLEAK:
- Repeated failing enable_event writes leaked trigger_data objects from
  event_enable_trigger_parse() in kmemleak before the patch and 0 after
  on both architectures.
- On arm64, kmem:kmalloc/kmem:kfree tracing confirmed that 5 failing
  writes each of enable_event, disable_event, enable_hist and
  disable_hist freed 0/5 trigger_data objects before and 5/5 after.
- Adding filtered/duplicate triggers and removing them still work with
  no KASAN or lockdep reports. ftracetest test.d/trigger gave identical
  per-test results before and after on both architectures (x86_64: 25
  passed, 8 failed, 4 unresolved, 8 unsupported; the 8 inter-event hist
  failures on the minimal busybox setup were pre-existing and not
  investigated).
- W=1 build of trace_events_trigger.o is clean (arm64).

Stable kernels were not booted. The same error path exists on v7.4,
v7.3 and active LTS trees (v6.18 through v6.1). This patch applies
cleanly to v7.3/v7.4; on v6.18 and older trees, out_free still calls
kfree(enable_data) (removed in v7.3 by commit a8aaf7445bfc), so
backports will need that context preserved.
---
 kernel/trace/trace_events_trigger.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/kernel/trace/trace_events_trigger.c b/kernel/trace/trace_events_trigger.c
index af68ded77445..4adaefd11322 100644
--- a/kernel/trace/trace_events_trigger.c
+++ b/kernel/trace/trace_events_trigger.c
@@ -1859,7 +1859,7 @@ int event_enable_trigger_parse(struct event_command *cmd_ops,
 	trace_event_put_ref(event_enable_file->event_call);
  out_free:
 	event_trigger_reset_filter(cmd_ops, trigger_data);
-	event_trigger_free(trigger_data);
+	trigger_data_free(trigger_data);
 
 	return ret;
 }

---
base-commit: 8adacc632295826572c52e8780d967ad38d6d93f
change-id: 20261222-fix-trace-enable-trigger-leak-c412a43da468

Best regards,
--  
Pavee Zheng <pavee.zheng@gmail.com>

