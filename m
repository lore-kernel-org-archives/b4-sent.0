From: Jacob Lefkowitz <jlefkowi@akamai.com>
Date: Thu, 17 Dec 2026 20:15:34 +0000
Subject: [PATCH 3/3] perf jevents: add Zen 5 CXL BW metrics
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-b4-pcie-and-cxl-metrics-v1-3-8de65fab1d20@akamai.com>
References: <20261217-b4-pcie-and-cxl-metrics-v1-0-8de65fab1d20@akamai.com>
In-Reply-To: <20261217-b4-pcie-and-cxl-metrics-v1-0-8de65fab1d20@akamai.com>
To: Peter Zijlstra <peterz@infradead.org>, Ingo Molnar <mingo@redhat.com>, 
 Arnaldo Carvalho de Melo <acme@kernel.org>, 
 Namhyung Kim <namhyung@kernel.org>, Mark Rutland <mark.rutland@arm.com>, 
 Alexander Shishkin <alexander.shishkin@linux.intel.com>, 
 Jiri Olsa <jolsa@kernel.org>, Ian Rogers <irogers@google.com>, 
 Adrian Hunter <adrian.hunter@intel.com>, 
 James Clark <james.clark@linaro.org>
Cc: linux-perf-users@vger.kernel.org, linux-kernel@vger.kernel.org, 
 mpelland@akamai.com, bchaney@akamai.com, jacoblefk@gmail.com, 
 Jacob Lefkowitz <jlefkowi@akamai.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=3378; i=jlefkowi@akamai.com;
 h=from:subject:message-id; bh=cn5Vyvn9PIPM1AjfrShk7iW4eC/nSvEL4BoC1bmDmtw=;
 b=owEBbQKS/ZANAwAKAdLKfgzjwTS1AcsmYgBrJELyK1LoPv2kQcBUo7hxEkDvNk5qHKGzgAyqy
 mStk3julCOJAjMEAAEKAB0WIQQKFmVpIhg7hFI7scTSyn4M48E0tQUCayRC8gAKCRDSyn4M48E0
 tYY8D/9SHT4sq2QROI9CoFd5iTW0smet+n1J7ZTZlEDpaFZPDAVWqf4RykiCaxmwXyB7+Ij/Dvq
 k0ayqehSIE1X/JC4xU3aauoa58tF73zesztUFlhZX4/d9X86IyYBMRm+zW9SI8p0RPEoxdrY9zr
 jGwWH/TlkaAWzL7aTwQcWh4EGP6yHb4VDtLjF2NbfvQdj3B0fR5w/p+Ak7E1T0/8qdoO0xwAhaj
 9L/2LwqUxEvdNLBVu9V4TqbTdDWJn3I5Vjx8NKnzmBxVGzZF7yZ8XZkgurXfncj2EJ5ce1RRm0u
 bPFtNmAvotAqe4Uj0LJCsQcrldL3yqjDXBdW7TBKUnyoZUUDJzrvbuAnB4IifZAlymwcFOza23N
 eoZT74gziTiXuPZCxnFtiyEN3asalkEwGbJmdDLcMP5ZPTJj1spA10X6rXG0oskghzFURJKjCps
 U80EsgoFBOPcpqPtxu+SvPWMLIzytZROzdGmaSmQgzYidEEJGQtdm+EWJKXCSXA3ucssGNntXW3
 Gjt+zfgmv/RpzkbYCsVnAUKdtLAWlVpDhUIYC7Yxs3M90Z4Ztfs71GtxxaJD3J09F5QA9AIqGSu
 WEQ3qLzyDGEt5r13uoPXqVBRuh+dMzzg4J93VDy3R+Q4ZE+93ofFw8tblhmywffFOm6Qp+AzaZ1
 zAY/MwiD7AjP+/g==
X-Developer-Key: i=jlefkowi@akamai.com; a=openpgp;
 fpr=0A16656922183B84523BB1C4D2CA7E0CE3C134B5
X-Endpoint-Received: by B4 Relay for jlefkowi@akamai.com/default with auth_id=1357
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add package-level CXL memory bandwidth metrics to amd_metrics.py,
targeting specifically Zen 5 processors.

The list of metrics added are:
- lpm_cxl_mem_bw_total_rd
- lpm_cxl_mem_bw_total_wr
- lpm_cxl_mem_bw_total

Each directional metric sums the four Data Fabric CXL links data beat
events and divides by the duration_time to report socket-wide bandwidth
in MB/s.

The way in which we measure the bandwidth comes from Section 8.1.3.2,
the beat size comes from Table 172, the measurement procedure comes
from Section 8.1.4, and the four CXL instances to sum over come
from Table 169 of PPR for AMD Family 1Ah Model 02h, Revision C1 Processors.

The metrics were tested on hardware with no CXL devices installed, but
they report as they should in that case.

perf stat -M lpm_cxl --per-socket --metric-only -j -a -- sleep 10

{"socket" : "S0", "counters" : 1, "MB/s  lpm_cxl_mem_bw_total_wr" : "0.0",
"MB/s  lpm_cxl_mem_bw_total" : "0.0",
"MB/s  lpm_cxl_mem_bw_total_rd" : "0.0"}

{"socket" : "S1", "counters" : 1, "MB/s  lpm_cxl_mem_bw_total_wr" : "0.0",
"MB/s  lpm_cxl_mem_bw_total" : "0.0",
"MB/s  lpm_cxl_mem_bw_total_rd" : "0.0"}

Signed-off-by: Jacob Lefkowitz <jlefkowi@akamai.com>
---
 tools/perf/pmu-events/amd_metrics.py | 47 ++++++++++++++++++++++++++++++++++++
 1 file changed, 47 insertions(+)

diff --git a/tools/perf/pmu-events/amd_metrics.py b/tools/perf/pmu-events/amd_metrics.py
index b05a7ae4b1a2..1d57397a3ea0 100755
--- a/tools/perf/pmu-events/amd_metrics.py
+++ b/tools/perf/pmu-events/amd_metrics.py
@@ -603,6 +603,52 @@ def AmdDfPcieDma() -> Optional[MetricGroup]:
     )
 
 
+def AmdCxl() -> Optional[MetricGroup]:
+    """ Data-Fabric sourced CXL metrics """
+    if _zen_model != 5:
+        return None
+
+    unit = "6.4e-5MB/s"
+    read_prefix = "local_or_remote_socket_read_data_beats_cxl"
+    write_prefix = "local_or_remote_socket_write_data_beats_cxl"
+
+    total_rd = (
+        Event(f"{read_prefix}_0")
+        + Event(f"{read_prefix}_1")
+        + Event(f"{read_prefix}_2")
+        + Event(f"{read_prefix}_3")
+    )
+
+    total_wr = (
+        Event(f"{write_prefix}_0")
+        + Event(f"{write_prefix}_1")
+        + Event(f"{write_prefix}_2")
+        + Event(f"{write_prefix}_3")
+    )
+
+    return MetricGroup(
+        "lpm_cxl",
+        [
+            Metric(
+                "lpm_cxl_mem_bw_total_rd",
+                "Total CXL read data bandwidth for accesses in local or remote socket",
+                d_ratio(total_rd, interval_sec), unit
+            ),
+            Metric(
+                "lpm_cxl_mem_bw_total_wr",
+                "Total CXL write data bandwidth for accesses in local or remote socket",
+                d_ratio(total_wr, interval_sec), unit
+            ),
+            Metric(
+                "lpm_cxl_mem_bw_total",
+                "Total CXL data bandwidth for accesses in local or remote socket",
+                d_ratio(total_rd + total_wr, interval_sec), unit
+            )
+        ],
+        description="CXL Memory Bandwidth"
+    )
+
+
 def main() -> None:
     global _args
     global _zen_model
@@ -643,6 +689,7 @@ def main() -> None:
         Rapl(),
         UncoreL3(),
         AmdDfPcieDma(),
+        AmdCxl(),
     ])
 
     if _args.metricgroups:

-- 
2.53.0

