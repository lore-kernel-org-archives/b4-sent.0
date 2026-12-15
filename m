From: Zijie Zhao <zzjas98@gmail.com>
Date: Tue, 15 Dec 2026 16:03:15 -0600
Subject: [PATCH] perf intel-pt: Fix off-by-one in AUX output hardware ID
 check
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-kbug-l2919-v1-1-c63aca5a7614@gmail.com>
X-B4-Tracking: v=1; b=H4sIACK5IWsC/yXMTQ5AMBBA4avIrDXp1F+4ilhUDQZBWkQi7q5Yf
 ov3LnBkmRwUwQWWDna8zB4YBmB6PXckuPEGJVWKChMx1nsnJpVjLpCMNjJrEhnF4IPVUsvnNyu
 r326vBzLbe4D7fgB08CVBbgAAAA==
X-Change-ID: 20261215-kbug-l2919-1ecac07d5034
To: Arnaldo Carvalho de Melo <acme@kernel.org>, 
 Namhyung Kim <namhyung@kernel.org>
Cc: Adrian Hunter <adrian.hunter@intel.com>, 
 Peter Zijlstra <peterz@infradead.org>, Ingo Molnar <mingo@redhat.com>, 
 Mark Rutland <mark.rutland@arm.com>, 
 Alexander Shishkin <alexander.shishkin@linux.intel.com>, 
 Jiri Olsa <jolsa@kernel.org>, Ian Rogers <irogers@google.com>, 
 James Clark <james.clark@linaro.org>, Andi Kleen <ak@linux.intel.com>, 
 linux-perf-users@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Zijie Zhao <zzjas98@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797372194; l=1670;
 i=zzjas98@gmail.com; s=20261209; h=from:subject:message-id;
 bh=oLfQl/puu1QcZW75taVF42jSEpxNrmqJTVf2DI9yRjs=;
 b=J0y+11njjwZ+J4m05+Eyoc6g290puaX4/XhWTSEJoM3fUvCGhPha228pLaY8sM5JFoc2F9Wx7
 L6qDN6EmreoB8Q5n1TFzWWfBwGusaydfdSyl9CllgR8t+aEUR32ppcQ
X-Developer-Key: i=zzjas98@gmail.com; a=ed25519;
 pk=HjBxYGLAafapgD/ZkFAPuZPQft4Em3KsG+24pbfhdm4=
X-Endpoint-Received: by B4 Relay for zzjas98@gmail.com/20261209 with auth_id=1816
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

intel_pt_process_aux_output_hw_id() rejects only hw_id values greater
than INTEL_PT_MAX_PEBS, but ptq->pebs[] has INTEL_PT_MAX_PEBS entries.
A PERF_RECORD_AUX_OUTPUT_HW_ID record with hw_id equal to
INTEL_PT_MAX_PEBS writes past the end of the heap-allocated
intel_pt_queue. Reject it too.

Found by a static analysis tool.

Fixes: dedcc0ea6ddc ("perf intel-pt: Add support for PERF_RECORD_AUX_OUTPUT_HW_ID")
Signed-off-by: Zijie Zhao <zzjas98@gmail.com>
---
Compiled tools/perf/util/intel-pt.o with the perf build system.
Not run against a crafted perf.data file.

The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- checkpatch.pl --strict: no errors or warnings.
---
 tools/perf/util/intel-pt.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/tools/perf/util/intel-pt.c b/tools/perf/util/intel-pt.c
index 9b7d315ca391..7a51ab1c08a7 100644
--- a/tools/perf/util/intel-pt.c
+++ b/tools/perf/util/intel-pt.c
@@ -3661,7 +3661,7 @@ static int intel_pt_process_aux_output_hw_id(struct intel_pt *pt,
 
 	queue = auxtrace_queues__sample_queue(&pt->queues, sample, pt->session);
 	evsel = evlist__id2evsel_strict(pt->session->evlist, sample->id);
-	if (!queue || !queue->priv || !evsel || hw_id > INTEL_PT_MAX_PEBS) {
+	if (!queue || !queue->priv || !evsel || hw_id >= INTEL_PT_MAX_PEBS) {
 		pr_err("Bad AUX output hardware ID\n");
 		return -EINVAL;
 	}

---
base-commit: a62bbc1d27d5a2c0a6814307f55ee82a865c416f
change-id: 20261215-kbug-l2919-1ecac07d5034

Best regards,
--  
Zijie Zhao <zzjas98@gmail.com>

