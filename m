From: Pavee Zheng <pavee.zheng@gmail.com>
Date: Sat, 02 Jan 2027 22:00:49 +0800
Subject: [PATCH] perf/core: Release aux_event reference in _free_event()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-patch-fix-perf-aux-event-refcount-leak-v1-1-27eab4f412f7@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWNQQrCMBREr1L+2g9pqgS9irhI48R+lTQkaQmU3
 t2ou3kMvLdRRhJkunQbJaySZQ4N+kNHbrLhAZZ7Y9JKG9UrzdEWN7GXyhHJs10qY0UonODdvLT
 xhn3xyaizHfRRDwbUZLHdUn+h6+3PeRmfcOVrp33/ABwPILGKAAAA
X-Change-ID: 20270102-patch-fix-perf-aux-event-refcount-leak-5709a324237e
To: Peter Zijlstra <peterz@infradead.org>, Ingo Molnar <mingo@redhat.com>, 
 Arnaldo Carvalho de Melo <acme@kernel.org>, 
 Namhyung Kim <namhyung@kernel.org>, Mark Rutland <mark.rutland@arm.com>, 
 Alexander Shishkin <alexander.shishkin@linux.intel.com>, 
 Jiri Olsa <jolsa@kernel.org>, Ian Rogers <irogers@google.com>, 
 Adrian Hunter <adrian.hunter@intel.com>, 
 James Clark <james.clark@linaro.org>
Cc: linux-perf-users@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Pavee Zheng <pavee.zheng@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798898453; l=2797;
 i=pavee.zheng@gmail.com; s=20261203; h=from:subject:message-id;
 bh=Iyzha8Oa1Ht5FLT8PgThzaUXHjwimeGEJLHEZVBYWu4=;
 b=TglqLCozV9aakjFfnNKyRkfqH5vpPtdI+oSRSsPc/x4cAKpgXu+ssf3f2iJAjB/zZjxKWRreO
 Fen0jnXJFJiDwRpNzCOkQ/kJF8unjTDsiXR+L4hDfxQSW+wPrzdP0yz
X-Developer-Key: i=pavee.zheng@gmail.com; a=ed25519;
 pk=tKWX/JHvHgKJscWsVefc3+t39eSysVDI8/ZkQl1Rlyo=
X-Endpoint-Received: by B4 Relay for pavee.zheng@gmail.com/20261203 with auth_id=1729
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In perf_event_open(), when perf_need_aux_event() is true,
perf_get_aux_event() takes a reference on group_leader and stores it in
event->aux_event. If a subsequent step before perf_install_in_context()
fails -- either exclusive_event_installable() returning false (-EBUSY)
or anon_inode_getfile() failing -- the error path unlocks ctx->mutex and
frees the event via put_event() -> _free_event().

Because perf_put_aux_event() is only called from perf_group_detach(),
an event that fails before being installed in the context never drops
its event->aux_event reference. On exclusive PMUs that support AUX
sampling or AUX pause/resume (such as Intel PT with attr.aux_sample_size
or attr.aux_pause, and ARM CoreSight ETM with attr.aux_pause), opening a
sibling on the same PMU, task, and CPU as the group leader
deterministically fails exclusive_event_installable() after
perf_get_aux_event() succeeds. This permanently leaks group_leader along
with its context, target task, PMU module reference, and
pmu->exclusive_cnt, blocking subsequent CPU-wide sessions on that PMU
until reboot.

Drop any remaining event->aux_event reference directly in _free_event()
via put_event(), matching how event->rb from perf_event_set_output() is
cleaned up on error paths. Avoid calling perf_put_aux_event() here, as
it is a perf_group_detach() helper whose non-sibling path assumes
ctx->lock and a non-NULL event->ctx (and on pre-v6.2 stable kernels
unconditionally dereferences event->ctx via __get_cpu_context()).

Fixes: ab43762ef010 ("perf: Allow normal events to output AUX data")
Cc: stable@vger.kernel.org
Signed-off-by: Pavee Zheng <pavee.zheng@gmail.com>
---
Notes:
- Prepared with assistance from an AI coding assistant; the call paths,
  locking/lifetime invariants, and pre-v6.2 stable backport safety were
  reviewed manually against the source tree.
- Verified with scripts/checkpatch.pl --strict; not compiled on a Linux
  build host or runtime-tested on Intel PT or ARM CoreSight ETM
  hardware.
---
 kernel/events/core.c | 7 +++++++
 1 file changed, 7 insertions(+)

diff --git a/kernel/events/core.c b/kernel/events/core.c
index 466f76ba50a3..17baf754caa5 100644
--- a/kernel/events/core.c
+++ b/kernel/events/core.c
@@ -5904,6 +5904,13 @@ static void _free_event(struct perf_event *event)
 		mutex_unlock(&event->mmap_mutex);
 	}
 
+	if (event->aux_event) {
+		struct perf_event *aux_event = event->aux_event;
+
+		event->aux_event = NULL;
+		put_event(aux_event);
+	}
+
 	perf_event_free_bpf_prog(event);
 	perf_free_addr_filters(event);
 

---
base-commit: 5be101d64ca8a26a1f513e2f449a9c9fdcfa6750
change-id: 20270102-patch-fix-perf-aux-event-refcount-leak-5709a324237e

Best regards,
--  
Pavee Zheng <pavee.zheng@gmail.com>

