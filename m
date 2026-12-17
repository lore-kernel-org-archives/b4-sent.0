From: Jacob Lefkowitz <jlefkowi@akamai.com>
Date: Thu, 17 Dec 2026 20:15:33 +0000
Subject: [PATCH 2/3] perf jevents: add Zen 5 data fabric CXL BW events
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-b4-pcie-and-cxl-metrics-v1-2-8de65fab1d20@akamai.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=3725; i=jlefkowi@akamai.com;
 h=from:subject:message-id; bh=n850YsfqTheHTC10Yd6J/5bwpTqaCN8SUtfvdGcpnxU=;
 b=owEBbQKS/ZANAwAKAdLKfgzjwTS1AcsmYgBrJELykUO1LP8ecdi7fKR5B5pQ6Ev96oCnh3boa
 FCzr9ZjNvOJAjMEAAEKAB0WIQQKFmVpIhg7hFI7scTSyn4M48E0tQUCayRC8gAKCRDSyn4M48E0
 tdqKD/9J/wFl2Z155wPLP8X/I67kPyzRMjbJY0Nnzy0bUMGY7T5JX6hNLDP/D8c/0yRE2wWycNF
 u6LjiOpfBtsg2wkT+/1JNw0Eli3aEGqEk+B/9frYGQ4yri3P8AoxCyMD8gtPz+M25AMkacjq3jt
 6Ox29fSFnvdUwSaD8gWNfWnneMgb/JMcvwshHnXFd5cxyGIIkHwTBOfDpCGo/jNEm1wPOH5inhQ
 6lTnB+4IE+5hnoqXWQXaYXNeX32AsKGAkpXZnUZZP+iCHNzjvitFr+vuGxCXhzypqly95MsmlK9
 tKbSQGFj1n/sIjhyurfOlzgWlSsb9XNID1YUDlihbA29P62JW3nIuqo1xfBb2HrOn3dWYViooEN
 z0rIsJY+NuotIXztrfTFNcKvXOEvL0kAgV9Sku5ekQ6g32JRu6WvKWWpk0jhJ5nFXzVTU3NWCGF
 PrXJckYBTUCitQI1O897KeGHMJnMNqfwBfbHJ66l/nf0fDmyhZx1mrzIXSWz79oDN6ACW0nbfPX
 urKlTzdRyNqIadyaMAuO35pYyCkYgV5/J9CMXlI+E53+yIwLvXLCE0VyKyhEZaROQSJkUCWMmSZ
 i50rrmzToQuiEnFyuf8PxIuFqMf5GdMS5M+YYhKKJ1Fj8N8Lo1n8edAAz7ZWuQM5+rimp8bcZ7X
 6gDE2DHKncuNNOQ==
X-Developer-Key: i=jlefkowi@akamai.com; a=openpgp;
 fpr=0A16656922183B84523BB1C4D2CA7E0CE3C134B5
X-Endpoint-Received: by B4 Relay for jlefkowi@akamai.com/default with auth_id=1357
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add AMD Zen 5 Data Fabric events for tracking CXL memory read and write
bandwidth across the four CXL instances.

The list of events added are:
- local_or_remote_socket_read_data_beats_cxl_(0|1|2|3),
- local_or_remote_socket_write_data_beats_cxl_(0|1|2|3)

Each event counts 64-byte data beats transferred over a CXL link using
event codes 0x31f, 0x35f, 0x39f, and 0x3df--representing 0-3,
respectively--with UMasks 0xffe (read) and 0xfff (write).

Event descriptions, event codes, and unit masks can be found in Sections
8.1.1 through 8.1.5.2 of the PPR for AMD Family 1Ah Model 02h, Revision
C1 Processors.

Signed-off-by: Jacob Lefkowitz <jlefkowi@akamai.com>
---
 .../pmu-events/arch/x86/amdzen5/data-fabric.json   | 64 ++++++++++++++++++++++
 1 file changed, 64 insertions(+)

diff --git a/tools/perf/pmu-events/arch/x86/amdzen5/data-fabric.json b/tools/perf/pmu-events/arch/x86/amdzen5/data-fabric.json
index fa06569d881d..cfc9eb191092 100644
--- a/tools/perf/pmu-events/arch/x86/amdzen5/data-fabric.json
+++ b/tools/perf/pmu-events/arch/x86/amdzen5/data-fabric.json
@@ -1630,5 +1630,69 @@
     "UMask": "0xf3e",
     "PerPkg": "1",
     "Unit": "DFPMC"
+  },
+  {
+    "EventName": "local_or_remote_socket_read_data_beats_cxl_0",
+    "PublicDescription": "Read data beats (64 bytes) for transactions between local or remote socket and the CXL interface at Link 0.",
+    "EventCode": "0x31f",
+    "UMask": "0xffe",
+    "PerPkg": "1",
+    "Unit": "DFPMC"
+  },
+  {
+    "EventName": "local_or_remote_socket_read_data_beats_cxl_1",
+    "PublicDescription": "Read data beats (64 bytes) for transactions between local or remote socket and the CXL interface at Link 1.",
+    "EventCode": "0x35f",
+    "UMask": "0xffe",
+    "PerPkg": "1",
+    "Unit": "DFPMC"
+  },
+  {
+    "EventName": "local_or_remote_socket_read_data_beats_cxl_2",
+    "PublicDescription": "Read data beats (64 bytes) for transactions between local or remote socket and the CXL interface at Link 2.",
+    "EventCode": "0x39f",
+    "UMask": "0xffe",
+    "PerPkg": "1",
+    "Unit": "DFPMC"
+  },
+  {
+    "EventName": "local_or_remote_socket_read_data_beats_cxl_3",
+    "PublicDescription": "Read data beats (64 bytes) for transactions between local or remote socket and the CXL interface at Link 3.",
+    "EventCode": "0x3df",
+    "UMask": "0xffe",
+    "PerPkg": "1",
+    "Unit": "DFPMC"
+  },
+  {
+    "EventName": "local_or_remote_socket_write_data_beats_cxl_0",
+    "PublicDescription": "Write data beats (64 bytes) for transactions between local or remote socket and the CXL interface at Link 0.",
+    "EventCode": "0x31f",
+    "UMask": "0xfff",
+    "PerPkg": "1",
+    "Unit": "DFPMC"
+  },
+  {
+    "EventName": "local_or_remote_socket_write_data_beats_cxl_1",
+    "PublicDescription": "Write data beats (64 bytes) for transactions between local or remote socket and the CXL interface at Link 1.",
+    "EventCode": "0x35f",
+    "UMask": "0xfff",
+    "PerPkg": "1",
+    "Unit": "DFPMC"
+  },
+  {
+    "EventName": "local_or_remote_socket_write_data_beats_cxl_2",
+    "PublicDescription": "Write data beats (64 bytes) for transactions between local or remote socket and the CXL interface at Link 2.",
+    "EventCode": "0x39f",
+    "UMask": "0xfff",
+    "PerPkg": "1",
+    "Unit": "DFPMC"
+  },
+  {
+    "EventName": "local_or_remote_socket_write_data_beats_cxl_3",
+    "PublicDescription": "Write data beats (64 bytes) for transactions between local or remote socket and the CXL interface at Link 3.",
+    "EventCode": "0x3df",
+    "UMask": "0xfff",
+    "PerPkg": "1",
+    "Unit": "DFPMC"
   }
 ]

-- 
2.53.0

