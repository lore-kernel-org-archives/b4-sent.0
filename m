From: Alireza Haghdoost <haghdoost@uber.com>
Date: Sat, 19 Dec 2026 19:36:13 -0800
Subject: [PATCH 4/5] perf data: Add --lazy-load-symbols option to perf data
 convert
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-perf-data-pprof-v1-4-c5c33b07f64d@uber.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=2154; i=haghdoost@uber.com;
 h=from:subject:message-id; bh=XB/k7mQl6AZ93TYkO6xLMWtnbOVd3F4WDV4LuWeGtTU=;
 b=owEBiQJ2/ZANAwAIAVNlBDxl2ALYAcsmYgBrJ043BiDvYh2WcgG/p6lluksWeBus1IOOp3b3P
 eGviEYHU12JAk8EAAEIADkWIQS5+sFL3gX/8PrA0S1TZQQ8ZdgC2AUCaydONxsUgAAAAAAEAA5t
 YW51MiwyLjUrMS4xMiwwLDMACgkQU2UEPGXYAths5g//YDzkoI7gwa3spCr5j56aSU/GobZEGzA
 xEZ3KmyzkCu7nnuA1ML7p2cERYfw2PhJ2BPsx15ZlEaTtMw+wRCKcIIqizZsZsyFxp5z+V9Us/7
 L9Wz9xDb3WfLiumiRZ+FrZ+EMtKgyV1xMRKFVEXLbKTgF3+xkFRBdxL/V/UbnKf94ljo2lp063j
 r0LDpoGd9Cg0I+A6FO5zhVyqmdjtDkmRmDupEVb5UnHPJFY6SuL7W18Y9+6p8ZXC2Yc/c+8fbi3
 ZE0wZaBnNoZ6VRkQd37Aw+gz6h30cufsfmxa6OgX0xIh88kDI9oeNjCT+wUn6bcPYUgZCxVnPaw
 xAXx/kYFje44JX4KorzB7e9BiUSS0/q3oCjXvU3dHR0adkLMOuIlPUDZqYSc4ifyP8RHC5Xov7b
 7/wBmRUnZEcCkAqw/wq/7gN4aNvBeI8MUUCPhXs61EU7sWnhYfPg1/mzaEYm26tCqjnoUG80svD
 vNxbKyVpNoVjb0m0+e8DPPngJ7P7Y0D67T54XobyabTXXuSk73hZFrBRrDZRW51n7dX23Tk1ALB
 AY8uENnss8scrxFEzhBIb/Bh6PAxi/fGjYd2Q/S81QILmIC5JXW+pMRi37fXQ9rNbVoVwB3TD1Q
 FVchpIL6k8AI7q8I7GMZovKmXuQYTbAHtMYcD6SPG6n7HqomJsYs=
X-Developer-Key: i=haghdoost@uber.com; a=openpgp;
 fpr=B9FAC14BDE05FFF0FAC0D12D5365043C65D802D8
X-Endpoint-Received: by B4 Relay for haghdoost@uber.com/default with auth_id=764
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Expose `symbol_conf.lazy_load_symbols` as `--lazy-load-symbols` in
`perf data convert`, matching `perf report`, `perf script`, and
`perf annotate`.

When converting profiles from large C++ or Go binaries, eager symbol
loading materializes every symbol in every mapped DSO even if only a
small fraction of symbols appear in callchains. Enabling
`--lazy-load-symbols` loads symbol names on demand and substantially
reduces converter RSS while producing identical output (on a
45,073-sample multi-process profile including 525 MiB C++ and 338 MiB
Go binaries, peak RSS drops from 332.2 MiB to 182.0 MiB with
byte-for-byte identical pprof output).

Signed-off-by: Alireza Haghdoost <haghdoost@uber.com>
---
 tools/perf/Documentation/perf-data.txt | 4 ++++
 tools/perf/builtin-data.c              | 2 ++
 2 files changed, 6 insertions(+)

diff --git a/tools/perf/Documentation/perf-data.txt b/tools/perf/Documentation/perf-data.txt
index d9cb496189fc..aef240ffb01e 100644
--- a/tools/perf/Documentation/perf-data.txt
+++ b/tools/perf/Documentation/perf-data.txt
@@ -39,6 +39,10 @@ OPTIONS for 'convert'
 --symfs=<directory>[,layout]::
 	Look for files with symbols relative to this directory.
 
+--lazy-load-symbols::
+	Read symbol names only when they are needed instead of eagerly
+	loading full symbol tables for every DSO.
+
 --tod::
 	Convert time to wall clock time.
 
diff --git a/tools/perf/builtin-data.c b/tools/perf/builtin-data.c
index 5ac83be59884..172e8c52a882 100644
--- a/tools/perf/builtin-data.c
+++ b/tools/perf/builtin-data.c
@@ -47,6 +47,8 @@ static const struct option data_options[] = {
 			   "Convert to gzipped pprof (profile.proto) format"),
 		OPT_CALLBACK(0, "symfs", NULL, "directory[,layout]", SYMFS_HELP,
 			     symbol__config_symfs),
+		OPT_BOOLEAN(0, "lazy-load-symbols", &symbol_conf.lazy_load_symbols,
+			    "Read symbol names only when they are needed"),
 		OPT_BOOLEAN(0, "tod", &opts.tod, "Convert time to wall clock time"),
 		OPT_BOOLEAN('f', "force", &opts.force, "don't complain, do it"),
 		OPT_BOOLEAN(0, "all", &opts.all, "Convert all events"),

-- 
Git-157)

