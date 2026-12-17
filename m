From: Jacob Lefkowitz <jlefkowi@akamai.com>
Date: Thu, 17 Dec 2026 20:15:32 +0000
Subject: [PATCH 1/3] perf jevents: add Zen 4/5 PCIe DMA BW metrics
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-b4-pcie-and-cxl-metrics-v1-1-8de65fab1d20@akamai.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=6751; i=jlefkowi@akamai.com;
 h=from:subject:message-id; bh=mHBGT1oaep5CkRSUWdqiNMhXLWQDGmGXrNOU+z5zXmE=;
 b=owEBbQKS/ZANAwAKAdLKfgzjwTS1AcsmYgBrJELyRopcoVPoqlK1oemeV2N4Q1ETu5RQitiK0
 rNHONApXUaJAjMEAAEKAB0WIQQKFmVpIhg7hFI7scTSyn4M48E0tQUCayRC8gAKCRDSyn4M48E0
 tQeyD/0eyIS3/N9eANZWrM+dfolo7QPKDNfm4W5A6mMF9mKEo6frYIau3jJiAoetrP/F5uczaSr
 S6NLUEgZxTQLnm5yx89CZD/+C/Hh3SGoJVNJq13v/jlgx3YfvjZ8KByEAMlEf4W9heowuLwp6N0
 8227f/S6ylA6P27y4vCgyr0YyGr3jSuWvcdbY/5nuil5W0ecsN/uU3kAA0Rd2xU/WX0l7JZpq2Y
 xIBJEGcAIxFSqFaRMAg27HECNRtVe1ifGnQDNAwpx3sqVLj4jkzjmJe98IOjVh2EDaNbjDQ9uMu
 1bn/wFqmRRBbbvLb+7yOkeD3pQV89vAG3zcgrCYBzuTgDNq/lCZeTfRrJKaTBa026lkqolxYKZW
 ESVkN64ogoPMDVJ8mAOZ63/5RCoqvJs5gzd+I8a8F1jiGbvG1bAXx/EowPOTAuaV/C5FNelyptK
 ngU7jDwB75YEDYvPO24qdg7AbxjtmkQ5Aw8okyOzZgjoTftJ5vkgfCUP3a+2lmfgXyJcNL3Qpn/
 Bkm1CSEw2lf3TPG+Oya/qFhDJub8jDcncItsoCTWVp7tLuku3KYtaMdwVAXaAyz9M0zDfIHXpE5
 H5eMx96x81fU4V0d3iSLFedksQHvuS5izb1cZJwmxAZMYpdVWvfph5ZLl60QDaEryfLMjdNIk59
 Mz311H63mb9YETQ==
X-Developer-Key: i=jlefkowi@akamai.com; a=openpgp;
 fpr=0A16656922183B84523BB1C4D2CA7E0CE3C134B5
X-Endpoint-Received: by B4 Relay for jlefkowi@akamai.com/default with auth_id=1357
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add metrics for PCIe DMA bandwidth on Zen 4 and 5, based on the
Data Fabric read and write data beat events. Reads are device
reads from host memory and writes are device writes into host memory.
Each direction is reported in total and split into local-socket and
remote-socket traffic. Zen 4 and Zen 5 report the same events, though they
are gathered in a different fashion (same underlying event codes with
different names but similar descriptions).

The exact list of added metrics are broken down below, with Zen 4 and
Zen 5 sharing some metrics.

Zen 4 and Zen 5:
- lpm_df_pcie_socket_(total|rd|wr|local|remote)
- lpm_df_pcie_io(0-3)_(rd|wr)_(local|remote)

Zen 4:
- lpm_df_pcie_socket_(rd|wr)_(local|remote)

Zen 5:
- lpm_df_pcie_io(4-7)_(rd|wr)_(local|remote)

These metrics were tested only on a Zen 5 machine with a pcie-heavy
workload, where we wrote and read from an nvme driver. The results of
the test are below.

perf stat -a --per-socket --metric-only -j -M lpm_df_pcie_socket -- \
sh -c '
numactl --interleave=all dd if=/dev/nvme0n1 of=/dev/null bs=1M \
count=20000 iflag=direct &
numactl --interleave=all dd if=/dev/zero of=~/pcie_test bs=1M \
count=10000 oflag=direct &
wait
'

{"socket" : "S0", "counters" : 1,
"MB/s  lpm_df_pcie_socket_rd" : "0.0",
"MB/s  lpm_df_pcie_socket_total" : "0.1",
"MB/s  lpm_df_pcie_socket_wr" : "0.0",
"MB/s  lpm_df_pcie_socket_remote" : "0.0",
"MB/s  lpm_df_pcie_socket_local" : "0.0"}
{"socket" : "S1", "counters" : 1,
"MB/s  lpm_df_pcie_socket_rd" : "2409.8",
"MB/s  lpm_df_pcie_socket_total" : "4766.7",
"MB/s  lpm_df_pcie_socket_wr" : "2356.9",
"MB/s  lpm_df_pcie_socket_remote" : "2363.4",
"MB/s  lpm_df_pcie_socket_local" : "2421.3"}

Signed-off-by: Jacob Lefkowitz <jlefkowi@akamai.com>
---
 tools/perf/pmu-events/amd_metrics.py | 110 +++++++++++++++++++++++++++++++++++
 1 file changed, 110 insertions(+)

diff --git a/tools/perf/pmu-events/amd_metrics.py b/tools/perf/pmu-events/amd_metrics.py
index 42569b9153f4..b05a7ae4b1a2 100755
--- a/tools/perf/pmu-events/amd_metrics.py
+++ b/tools/perf/pmu-events/amd_metrics.py
@@ -494,6 +494,115 @@ def UncoreL3():
     ], description="L3 cache breakdown per CCX")
 
 
+def AmdDfPcieDma() -> Optional[MetricGroup]:
+    scale = "6.4e-5MB/s"
+
+    def df_rate(beats):
+        return d_ratio(beats, interval_sec)
+
+    def ev(loc, op, n):
+        return Event(pattern.format(loc=loc, op=op, n=n))
+
+    def df_sum(exprs):
+        return sum(exprs[1:], exprs[0])
+
+    def df_metric(name, desc, beats, where):
+        return Metric(
+            name,
+            f"PCIe DMA {desc} bandwidth {where}.",
+            df_rate(beats), scale
+        )
+
+    def df_split(name, where, rd_l, rd_r, wr_l, wr_r):
+        """ Generate a complete list of local/remote rd/wr metrics """
+        return [
+            df_metric(f"{name}_rd_local", "local-socket read", rd_l, where),
+            df_metric(f"{name}_wr_local", "local-socket write", wr_l, where),
+            df_metric(f"{name}_rd_remote", "remote-socket read", rd_r, where),
+            df_metric(f"{name}_wr_remote", "remote-socket write", wr_r, where),
+        ]
+
+    def resolve(count, prefix, label):
+        """ Normalize the event information for either zen4 or zen 5 """
+        return [
+            (f"{prefix}{n}", label.format(n=n),
+             ev("local", "read", n), ev("remote", "read", n),
+             ev("local", "write", n), ev("remote", "write", n)
+             ) for n in range(count)
+        ]
+
+    # IOM and IO events count the same underlying hardware, they just do so differently per
+    # generation. The exposed metrics will normalize this to expose the same metrics on
+    # Zen 4 and Zen 5.
+    gens = {
+        4: (4, "io", "IO Root Complex {n}", "{loc}_socket_upstream_{op}_beats_iom{n}"),
+        5: (8, "io", "IO Root Complex {n}", "{loc}_socket_upstream_{op}_data_beats_io_{n}")
+    }
+
+    if _zen_model not in gens:
+        return None
+
+    count, prefix, label, pattern = gens[_zen_model]
+    units = resolve(count, prefix, label)
+
+    unit_groups = []
+    for unit, where, rd_l, rd_r, wr_l, wr_r in units:
+        name = f"lpm_df_pcie_{unit}"
+        unit_groups.append(
+            MetricGroup(
+                name,
+                df_split(name, f"at {where}", rd_l, rd_r, wr_l, wr_r),
+                description=f"PCIe DMA bandwidth at {where}",
+            )
+        )
+
+    _, _, rd_ls, rd_rs, wr_ls, wr_rs = zip(*units)
+    all_rd_l, all_rd_r = df_sum(rd_ls), df_sum(rd_rs)
+    all_wr_l, all_wr_r = df_sum(wr_ls), df_sum(wr_rs)
+
+    # Technically, we can have Zen5 use the individual local and remote events and sum then
+    # individually, but that would mean multiple metric groups will multiplex by default, so we
+    # use the combined local_or_remote event to prevent this scenario.
+
+    # Use combined local_or_remote metrics on Zen 5 to prevent multiplexing on:
+    # lpm_df_pcie_socket_rd, lpm_df_pcie_socket_wr, and lpm_df_pcie_socket_total
+    if _zen_model == 5:
+        all_rd = df_sum([ev("local_or_remote", "read", n) for n in range(count)])
+        all_wr = df_sum([ev("local_or_remote", "write", n) for n in range(count)])
+    else:
+        all_rd = all_rd_l + all_rd_r
+        all_wr = all_wr_l + all_wr_r
+
+    name = "lpm_df_pcie_socket"
+    where = "over all units"
+    socket_metrics = [
+        df_metric(f"{name}_total", "read plus write", all_rd + all_wr, where),
+        df_metric(f"{name}_rd", "read", all_rd, where),
+        df_metric(f"{name}_wr", "write", all_wr, where),
+        df_metric(f"{name}_local", "local-socket read plus write",
+                  all_rd_l + all_wr_l, where),
+        df_metric(f"{name}_remote", "remote-socket read plus write",
+                  all_rd_r + all_wr_r, where),
+    ]
+
+    # upstream_dma_{read,write}_bandwidth_for_{local,remote}_socket.
+    # These metrics exist on Zen 5 already.
+    if _zen_model == 4:
+        socket_metrics += df_split(name, where, all_rd_l, all_rd_r, all_wr_l, all_wr_r)
+
+    socket_group = MetricGroup(
+        name,
+        socket_metrics,
+        description="PCIe DMA bandwidth summed over all units",
+    )
+
+    return MetricGroup(
+        "lpm_df_pcie_dma",
+        [socket_group, *unit_groups],
+        description="PCIe DMA bandwidth",
+    )
+
+
 def main() -> None:
     global _args
     global _zen_model
@@ -533,6 +642,7 @@ def main() -> None:
         Idle(),
         Rapl(),
         UncoreL3(),
+        AmdDfPcieDma(),
     ])
 
     if _args.metricgroups:

-- 
2.53.0

