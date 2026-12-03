From: Weidong Wang <weidongw@illinois.edu>
Date: Wed, 02 Dec 2026 20:23:59 -0600
Subject: [PATCH] perf annotate: Return an error for --gtk with
 --show-nr-samples
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261202-kbug-l1942-v1-1-67b010d660ea@illinois.edu>
X-B4-Tracking: v=1; b=H4sIAL7SEGsC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIKGbnVSarptjaGlipGtmYmyebGySYmlkYaQE1FBQlJqWWQE2LDoWwi8
 uTcpKTS4BmaBUWwsAQCmtaW4AAAA=
X-Change-ID: 20261202-kbug-l1942-6437c34d9282
To: Arnaldo Carvalho de Melo <acme@kernel.org>, 
 Namhyung Kim <namhyung@kernel.org>
Cc: Peter Zijlstra <peterz@infradead.org>, Ingo Molnar <mingo@redhat.com>, 
 Mark Rutland <mark.rutland@arm.com>, 
 Alexander Shishkin <alexander.shishkin@linux.intel.com>, 
 Jiri Olsa <jolsa@kernel.org>, Ian Rogers <irogers@google.com>, 
 Adrian Hunter <adrian.hunter@intel.com>, 
 James Clark <james.clark@linaro.org>, linux-perf-users@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796264638; l=1700;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=uuDV7+AADJN0fxVvmtZuEJXn72o/GjPXOIOVDTEoA2M=;
 b=pGYgBuc+kh7xLUdszIU9TkVDvE+AzI60gHSTVqnBbAafOm43FH7lMYtHyQM6tCO5zf9KEf4nw
 gy3g5FdJAvXCtHcNg2wLcibxxF6t3APnkhCkKgdppZkS8TVgjARmKCe
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

cmd_annotate() rejects --show-nr-samples in --gtk mode by printing an
error and returning ret. At that point ret holds the successful result
of hists__init() and is not updated again, so it is 0 and perf annotate
exits with status 0 without doing anything.

Return -EINVAL instead, as the other option checks in the function do,
so the failure is visible to callers.

Found by a static analysis tool.

The fix and this changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Fixes: 1ac39372e06f ("perf annotate stdio: Support --show-nr-samples option")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
Tested on x86_64 with perf built with GTK4=1, before and after this
patch: "perf annotate --gtk --show-nr-samples" prints the error and
exits with status 0 before, and with status 234 (-EINVAL) after.

Testing:
- checkpatch.pl --strict: no errors or warnings.
---
 tools/perf/builtin-annotate.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/tools/perf/builtin-annotate.c b/tools/perf/builtin-annotate.c
index 65846110c309..f3041479a528 100644
--- a/tools/perf/builtin-annotate.c
+++ b/tools/perf/builtin-annotate.c
@@ -839,7 +839,7 @@ int cmd_annotate(int argc, const char **argv)
 #ifdef HAVE_GTK4_SUPPORT
 	if (symbol_conf.show_nr_samples && annotate.use_gtk) {
 		pr_err("--show-nr-samples is not available in --gtk mode at this time\n");
-		return ret;
+		return -EINVAL;
 	}
 #endif
 

---
base-commit: 316fdb2d4ed172316923794f91dc9cd2b44bebfd
change-id: 20261202-kbug-l1942-6437c34d9282

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

