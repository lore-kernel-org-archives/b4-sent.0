From: Alireza Haghdoost <haghdoost@uber.com>
Date: Fri, 18 Dec 2026 15:25:56 -0800
Subject: [PATCH] perf machine: Account for arm64 leaf_frame_caller in
 max_stack limit
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-perf-arm64-max-stack-v1-1-3fb0b5854075@uber.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ6CQAxG4auQrm3CDIjgVYyLcfzBakDSoiEh3
 N0Rlt/ivYUMKjA6ZwspvmLyHhLcIaP4CEMHlnsy+dxXzruaR2jLQfuq5D7MbFOIL/axRnFCU5T
 NkVI6KlqZt+3luts+tyfi9H/Ruv4AKXrszXgAAAA=
X-Change-ID: 20261218-perf-arm64-max-stack-2c8e37e93495
To: Peter Zijlstra <peterz@infradead.org>, Ingo Molnar <mingo@redhat.com>, 
 Arnaldo Carvalho de Melo <acme@kernel.org>, 
 Namhyung Kim <namhyung@kernel.org>, Mark Rutland <mark.rutland@arm.com>, 
 Alexander Shishkin <alexander.shishkin@linux.intel.com>, 
 Jiri Olsa <jolsa@kernel.org>, Ian Rogers <irogers@google.com>, 
 Adrian Hunter <adrian.hunter@intel.com>, 
 James Clark <james.clark@linaro.org>, 
 Alexandre Truong <alexandre.truong@arm.com>, 
 German Gomez <german.gomez@arm.com>
Cc: Arnaldo Carvalho de Melo <acme@redhat.com>, 
 linux-perf-users@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Alireza Haghdoost <haghdoost@uber.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=2567; i=haghdoost@uber.com;
 h=from:subject:message-id; bh=iQyrwVZfPEBkulIzq9eFBrVOoX2jnfy6SXX58g2ZXpg=;
 b=owEBiQJ2/ZANAwAIAVNlBDxl2ALYAcsmYgBrJcEhwlYtAavZb6zp/sGC5HXbjtBt53Nrb+l/s
 wye895gf4WJAk8EAAEIADkWIQS5+sFL3gX/8PrA0S1TZQQ8ZdgC2AUCayXBIRsUgAAAAAAEAA5t
 YW51MiwyLjUrMS4xMiwwLDMACgkQU2UEPGXYAtjCrw//U+ETCXQ4oGbAE7Ax2hSwox9eR+72vc4
 rDc32HOwdKgPj5Q9Io7d9D8T+kQfsVcF9ji8DQBsAF5DXOqsz5IisyyTV7/PqsyscF8YZnlwpNB
 P1DO+cKH+E27kikJf+L+z6cL7XcIcUyL6Gq9ga8Dz+wc/F1rNMLaw8Kat9kj3MdypzD8twH6cAI
 uSMUl3n6Y43XkxlYpZCeV9zQZLRHHNP7D84ObYnH7o2SovcsGYZkx110jhsuoX2gZLPPEyBvb2x
 VoMYTcu7PdOyuD2cBS9rNLfi0UMl1dQDwRHMlxEw/bbI29w5+k/9EyplpVxTWiUERfMsAJolL+a
 Erapr7sez40n/7PewapNzHpfwMEpv0BIeaxknBr6CbHPRlSbuX/Gm03LSa5ctaz5c96suFWk2Eo
 kjW/3HvcvVohnvBLx9s8RMiYbJHuUkxClJqaAFpYlCzfEq18TEOmTii3Cr+KeBP7smYlhDUMdLF
 1lkP3gf2zsYlGalgDMEtBB7D1lP1HDXiikumW4OTDltM8AE6cW+TnWgTLwjFcsVPo+KZwqzQq6S
 falIDXkFe6kRmUhzzry9QlJulJSBGfcDX2HjrYoOW0itLywuUXES4smDoXH411pOWaw1G0k+BoR
 lOn2ych8SXm9d2JVJrKF9oF2B4IauvQF7MwR5wxuCZmxTczT7/0k=
X-Developer-Key: i=haghdoost@uber.com; a=openpgp;
 fpr=B9FAC14BDE05FFF0FAC0D12D5365043C65D802D8
X-Endpoint-Received: by B4 Relay for haghdoost@uber.com/default with auth_id=764
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Prevent arm64 frame pointer callchains from exceeding max_stack when
the missing leaf caller is injected.

thread__resolve_callchain_sample() caps sampled callchain IPs using
nr_entries < max_stack, counting non-context IPs (ip <
PERF_CONTEXT_MAX). On arm64, perf record --call-graph fp records
PERF_REG_ARM64_LR, and thread__resolve_callchain_sample() injects the
missing leaf caller via get_leaf_frame_caller() and add_callchain_ip()
without counting it or checking max_stack.

If leaf_frame_caller is injected before nr_entries reaches max_stack,
for example when a sample has at least max_stack raw IPs or injection
occurs at the max_stack-th slot, perf script --no-inline --max-stack N
can emit N + 1 frames.

Count leaf_frame_caller and break when nr_entries >= max_stack. Defer
counting chain->ips[j] until after it is added. Since leaf_frame_caller
always precedes chain->ips[j] in both ORDER_CALLEE and ORDER_CALLER,
this caps sampled callchain IPs at max_stack in both modes without
dropping leaf_frame_caller at the boundary.

Fixes: 32bfa5bf71db ("perf machine: Add a mechanism to inject stack frames")
Signed-off-by: Alireza Haghdoost <haghdoost@uber.com>
---
 tools/perf/util/machine.c | 10 +++++++---
 1 file changed, 7 insertions(+), 3 deletions(-)

diff --git a/tools/perf/util/machine.c b/tools/perf/util/machine.c
index 15e1aec9fc6c..a72701d3f572 100644
--- a/tools/perf/util/machine.c
+++ b/tools/perf/util/machine.c
@@ -3019,9 +3019,8 @@ static int thread__resolve_callchain_sample(struct thread *thread,
 			continue;
 #endif
 		ip = chain->ips[j];
-		if (ip < PERF_CONTEXT_MAX)
-                       ++nr_entries;
-		else if (callchain_param.order != ORDER_CALLEE) {
+		if (ip >= PERF_CONTEXT_MAX &&
+		    callchain_param.order != ORDER_CALLEE) {
 			err = find_prev_cpumode(chain, thread, cursor, parent,
 						root_al, &cpumode, j, symbols);
 			if (err)
@@ -3054,6 +3053,8 @@ static int thread__resolve_callchain_sample(struct thread *thread,
 						false, NULL, NULL, 0, symbols);
 				if (err)
 					return (err < 0) ? err : 0;
+				if (++nr_entries >= max_stack)
+					break;
 			}
 		}
 
@@ -3063,6 +3064,9 @@ static int thread__resolve_callchain_sample(struct thread *thread,
 
 		if (err)
 			return (err < 0) ? err : 0;
+
+		if (ip < PERF_CONTEXT_MAX)
+			++nr_entries;
 	}
 
 	return 0;

---
base-commit: 05ea09167e4e455edafe3bb7d8e2d09e820675bb
change-id: 20261218-perf-arm64-max-stack-2c8e37e93495

Best regards,
--  
Alireza Haghdoost <haghdoost@uber.com>

