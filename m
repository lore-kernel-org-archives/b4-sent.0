From: Weidong Wang <weidongw@illinois.edu>
Date: Wed, 23 Dec 2026 00:32:57 -0600
Subject: [PATCH] perf regs: Skip x86 SDT register names that fill new_reg[]
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-kbug-l2415-v1-1-44eb93b3345c@illinois.edu>
X-B4-Tracking: v=1; b=H4sIABhrK2sC/yXMQQ5AMBBA0avIrDXRoRKuIhZtDQZBWkQi7q5Yv
 sX/F3hyTB7K6AJHB3te5gAZR2B7PXckuAkGTDCXiKkYzd6JCTOphExzZVutDOkCQrA6avn8ZlX
 92+9mILu9B7jvB3q3PeduAAAA
X-Change-ID: 20261223-kbug-l2415-1365cfa5bea9
To: Arnaldo Carvalho de Melo <acme@kernel.org>, 
 Namhyung Kim <namhyung@kernel.org>
Cc: Peter Zijlstra <peterz@infradead.org>, Ingo Molnar <mingo@redhat.com>, 
 Mark Rutland <mark.rutland@arm.com>, 
 Alexander Shishkin <alexander.shishkin@linux.intel.com>, 
 Jiri Olsa <jolsa@kernel.org>, Ian Rogers <irogers@google.com>, 
 Adrian Hunter <adrian.hunter@intel.com>, 
 James Clark <james.clark@linaro.org>, 
 Masami Hiramatsu <mhiramat@kernel.org>, linux-perf-users@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798007576; l=1800;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=rmj2HMt4SGDQZfNnoPU+I0whZvf3ii9KxlM/elZAEt8=;
 b=SH5arU9E16jOK/PJE1gDhimeZaevkBF5ZWLzAG0FmwLcjLn7tuZv0FNYl7AqBPASzwCaEEN0S
 WnbGvry+NUWCf72DcCNuNZQkJwCcdpU8+pEAPV4fKD9GP1+D45JIsP6
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

__perf_sdt_arg_parse_op_x86() only skips register names longer than
SDT_REG_NAME_SIZE, so a 6-character name such as %xmm10 fills
new_reg[] without a terminating NUL and strlen(new_reg) reads past
the array. Skip names of SDT_REG_NAME_SIZE characters as well.

Found by a static analysis tool.

Fixes: d451a205da29 ("perf/sdt/x86: Move OP parser to tools/perf/arch/x86/")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested: util/perf-regs-arch/perf_regs_x86.o (make -C tools/perf).
- The parser built stand-alone with -fsanitize=address reports a stack
  over-read for "%xmm10" before the change and skips it after.
- checkpatch.pl --strict: no errors or warnings.
---
 tools/perf/util/perf-regs-arch/perf_regs_x86.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/tools/perf/util/perf-regs-arch/perf_regs_x86.c b/tools/perf/util/perf-regs-arch/perf_regs_x86.c
index ef68db9d03d9..31d721e4642c 100644
--- a/tools/perf/util/perf-regs-arch/perf_regs_x86.c
+++ b/tools/perf/util/perf-regs-arch/perf_regs_x86.c
@@ -185,7 +185,7 @@ int __perf_sdt_arg_parse_op_x86(char *old_op, char **new_op)
 	 */
 	if (strchr(old_op, ',') || strchr(old_op, '$') ||
 	    regexec(&sdt_op_regex, old_op, 6, rm, 0)   ||
-	    rm[4].rm_eo - rm[4].rm_so > SDT_REG_NAME_SIZE) {
+	    rm[4].rm_eo - rm[4].rm_so >= SDT_REG_NAME_SIZE) {
 		pr_debug4("Skipping unsupported SDT argument: %s\n", old_op);
 		return SDT_ARG_SKIP;
 	}

---
base-commit: 58208ad9ac223d528fb595e3136d9ad65a128569
change-id: 20261223-kbug-l2415-1365cfa5bea9

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

