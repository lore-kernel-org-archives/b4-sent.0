From: Alireza Haghdoost <haghdoost@uber.com>
Date: Sat, 19 Dec 2026 19:36:14 -0800
Subject: [PATCH 5/5] perf test: Add shell test for perf data convert
 --to-pprof
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-perf-data-pprof-v1-5-c5c33b07f64d@uber.com>
References: <20261219-perf-data-pprof-v1-0-c5c33b07f64d@uber.com>
In-Reply-To: <20261219-perf-data-pprof-v1-0-c5c33b07f64d@uber.com>
To: Arnaldo Carvalho de Melo <acme@kernel.org>, 
 Namhyung Kim <namhyung@kernel.org>
Cc: Peter Zijlstra <peterz@infradead.org>, Ingo Molnar <mingo@redhat.com>, 
 Mark Rutland <mark.rutland@arm.com>, 
 Alexander Shishkin <alexander.shishkin@linux.intel.com>, 
 Jiri Olsa <jolsa@kernel.org>, Ian Rogers <irogers@google.com>, 
 Adrian Hunter <adrian.hunter@intel.com>, 
 James Clark <james.clark@linaro.org>, linux-perf-users@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Alireza Haghdoost <haghdoost@uber.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=4427; i=haghdoost@uber.com;
 h=from:subject:message-id; bh=qs6yrSN43AvSM/QUTAr7DxCF4cg04E40mT0b/MiC1yc=;
 b=owEBiQJ2/ZANAwAIAVNlBDxl2ALYAcsmYgBrJ0435+nA2/u1251BtsMgBQBsDJji/PJoCrNy9
 70EYjbe/deJAk8EAAEIADkWIQS5+sFL3gX/8PrA0S1TZQQ8ZdgC2AUCaydONxsUgAAAAAAEAA5t
 YW51MiwyLjUrMS4xMiwwLDMACgkQU2UEPGXYAtiSAQ//Yk8f6v7r00FaTolj/nnilT9F72f/Tg3
 mxFY32Gb6uNazOpycXQqEFZ3V8v1IeA2Op90S7LSxlmBPuxyfiFvu0GG+xK2EDfXujIwdGytZvi
 vR9g8zoKxTla5MG8UakbeIcE+S+WBFK5r0dLbjdEjvx3dlqUX81fQpnhGsr63+TELnwfqchV7id
 ZoRdzgQfABpnTXTB3YfEI8rYG6BSXEk6o6gnq8qoo4vhjKrGOF8NZhwiImQT0M/vemOFQ0yAMxz
 kPhinmitljPFoUB6qN9ScQrzmGbcnW5soTYzEseM+eZkO5XVF9GUSNo7dlvrLAI1B/hj939F9vO
 jYW7/Dt+V/icya6C3lxfEdyF+JiVn3DQ3iSUSsJg8vf82QGu78f97pu94v39j/Tn1+M+YXzXSEG
 dtRWeiVt84G1tQcYr9nnWNnNqvtm/M2/BHcIyariC+3GDhqYO5rcGVvrbpctDNjgk3GypFB4253
 a+uQvyfDFqx3/CQB7A4AgcujitNY2VUTEwHHO4Q08dAPAGwH2Y0fBGzlPFqsnUCrSw0cKcCCrJ5
 7kb9UyCNww8hcscVfO0jtRJHE3h2LFy9Zgt0gdFDenG+HLlrmjOTK1z4dN9jeNhWvfXt0vDjXuU
 IE2p/qb9VtLaeOmywSJWVbzMQ8sVsN+aelBLEIRXpl4CO+TIkz+o=
X-Developer-Key: i=haghdoost@uber.com; a=openpgp;
 fpr=B9FAC14BDE05FFF0FAC0D12D5365043C65D802D8
X-Endpoint-Received: by B4 Relay for haghdoost@uber.com/default with auth_id=764
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add `test_perf_data_converter_pprof.sh` covering:
- File-mode `perf data convert --to-pprof` conversion of a recorded
  callchain workload, checking gzip validity and running `go tool pprof`
  (`-top` and `-traces`) when `go` is available.
- `--lazy-load-symbols` byte-for-byte parity against eager symbol
  loading.
- DWARF call-graph (`--call-graph dwarf`) conversion (gated on DWARF
  unwind support) verifying multi-frame user-space stacks are preserved.
- Pipe-mode end-to-end streaming with both explicit `-i -` and implicit
  FIFO stdin.
- Clean SKIP (exit 2) when perf is built without zlib support.

Signed-off-by: Alireza Haghdoost <haghdoost@uber.com>
---
 .../tests/shell/test_perf_data_converter_pprof.sh  | 124 +++++++++++++++++++++
 1 file changed, 124 insertions(+)

diff --git a/tools/perf/tests/shell/test_perf_data_converter_pprof.sh b/tools/perf/tests/shell/test_perf_data_converter_pprof.sh
new file mode 100755
index 000000000000..c2762a1c6f10
--- /dev/null
+++ b/tools/perf/tests/shell/test_perf_data_converter_pprof.sh
@@ -0,0 +1,124 @@
+#!/bin/sh
+# SPDX-License-Identifier: GPL-2.0
+# 'perf data convert --to-pprof' command test
+
+set -e
+
+if ! perf check feature -q zlib; then
+	echo "SKIP: perf built without zlib support"
+	exit 2
+fi
+
+err=0
+perfdata=$(mktemp /tmp/__perf_test.perf.data.XXXXXX)
+result=$(mktemp /tmp/__perf_test.output.pprof.XXXXXX)
+result_lazy=$(mktemp /tmp/__perf_test.output.pprof.lazy.XXXXXX)
+
+cleanup()
+{
+	rm -f "${perfdata}" "${result}" "${result_lazy}"
+	trap - EXIT TERM INT
+}
+trap cleanup EXIT TERM INT
+
+validate_pprof()
+{
+	file="$1"
+	label="$2"
+
+	if ! gzip -t "$file" 2>/dev/null; then
+		echo "$label: invalid gzip stream [FAILED]"
+		err=1
+		return
+	fi
+
+	raw_size=$(gzip -dc "$file" | wc -c)
+	if [ "$raw_size" -le 0 ]; then
+		echo "$label: empty decompressed payload [FAILED]"
+		err=1
+		return
+	fi
+
+	if command -v go >/dev/null 2>&1; then
+		if ! go tool pprof -top "$file" >/dev/null 2>&1; then
+			echo "$label: go tool pprof -top failed [FAILED]"
+			err=1
+			return
+		fi
+		if ! go tool pprof -traces "$file" >/dev/null 2>&1; then
+			echo "$label: go tool pprof -traces failed [FAILED]"
+			err=1
+			return
+		fi
+	fi
+
+	echo "$label [SUCCESS]"
+}
+
+test_pprof_convert()
+{
+	perf record -o "$perfdata" -F 99 -g -- perf test -w noploop
+	perf data convert --to-pprof "$result" --force -i "$perfdata"
+	validate_pprof "$result" "pprof file conversion"
+}
+
+test_pprof_lazy_parity()
+{
+	perf data convert --to-pprof "$result_lazy" --lazy-load-symbols \
+		--force -i "$perfdata"
+	validate_pprof "$result_lazy" "pprof --lazy-load-symbols conversion"
+
+	if ! cmp -s "$result" "$result_lazy"; then
+		echo "pprof eager vs --lazy-load-symbols mismatch [FAILED]"
+		err=1
+		return
+	fi
+	echo "pprof eager vs --lazy-load-symbols parity [SUCCESS]"
+}
+
+test_pprof_dwarf()
+{
+	if ! perf check feature -q libdw-dwarf-unwind &&
+	   ! perf check feature -q libunwind; then
+		echo "pprof DWARF call-graph skipped (no DWARF unwind support)"
+		return
+	fi
+	if ! perf record -o "$perfdata" -F 99 --call-graph dwarf -- \
+	     perf test -w noploop >/dev/null 2>&1; then
+		echo "pprof DWARF call-graph skipped (record unsupported)"
+		return
+	fi
+	perf data convert --to-pprof "$result" --force -i "$perfdata"
+	validate_pprof "$result" "pprof DWARF call-graph conversion"
+
+	if command -v go >/dev/null 2>&1; then
+		# Verify DWARF unwinding produced multi-frame stacks (>1 frame).
+		if ! go tool pprof -traces "$result" | awk '
+			/^---/ { if (n > 1) ok = 1; n = 0; next }
+			/^[[:space:]]+/ { n++ }
+			END { exit !(ok || n > 1) }'; then
+			echo "pprof DWARF call-graph: expected multi-frame stacks [FAILED]"
+			err=1
+			return
+		fi
+	fi
+	echo "pprof DWARF call-graph multi-frame check [SUCCESS]"
+}
+
+test_pprof_pipe()
+{
+	perf record -o - -F 99 -g -- perf test -w noploop | \
+		perf data convert --to-pprof - -i - > "$result"
+	validate_pprof "$result" "pprof pipe conversion"
+
+	perf record -o - -F 99 -g -- perf test -w noploop | \
+		perf data convert --to-pprof "$result" --force
+	validate_pprof "$result" "pprof pipe conversion (implicit stdin)"
+}
+
+test_pprof_convert
+test_pprof_lazy_parity
+test_pprof_dwarf
+test_pprof_pipe
+
+exit ${err}

-- 
Git-157)

