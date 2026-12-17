From: Jacob Lefkowitz <jlefkowi@akamai.com>
Subject: [PATCH 0/3] perf jevents: Add Zen 4/5 DF PCIe & CXL BW metrics
Date: Thu, 17 Dec 2026 20:15:31 +0000
Message-Id: <20261217-b4-pcie-and-cxl-metrics-v1-0-8de65fab1d20@akamai.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x3MTQrCMBBA4auUWXfAiZr+XKW4iJPRDrRpSEQKI
 Xc3uPwW7xXIklQyzF2BJF/NeoQG6jvg1YW3oPpmMBdjiWjC5w0jq6ALHvnccJdPUs7oRhrNndh
 fBwutjkleev7Py6PWH1X5vURpAAAA
X-Change-ID: 20261119-b4-pcie-and-cxl-metrics-a818251cd376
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=1491; i=jlefkowi@akamai.com;
 h=from:subject:message-id; bh=bdPldvibRaTaECdY1rB0U+RZ7FTqOAA/o1DTCumea6E=;
 b=owEBbQKS/ZANAwAKAdLKfgzjwTS1AcsmYgBrJELxLu1nCDYWd6pQeSwwibdz35G/OLjBsbUTX
 5lNVVLMpSSJAjMEAAEKAB0WIQQKFmVpIhg7hFI7scTSyn4M48E0tQUCayRC8QAKCRDSyn4M48E0
 tQAkD/9QBtwDMCqKKeYfsNBG4tvE6WbyWo+6wOV1cobgE533nevNcMJ8sxWu4sAUq655mevR7UC
 dhlFySUaDzU1z4+vmkjT+zLGbswZ5iXLDGjqd3o4gbpsBDW0Vao+BveaRBE7NIgKlFqNq9oxYv7
 KiIXUTkswMa0rxtO5O9a7QtBA4m6WEFDysQiuNkKHr2hua+V614UkmrY/grZDIOlS0ocVBmhUGn
 H8VY9HRebIO9pvQLQ7yKeiv2PW/zqJCK2vWja+Be9IO3sXVppvRdnop1R0djuovvL/fid5xCNyy
 6k/hJ+skVwN6f1E8pFiqoIWyORZUSH2a7xQIjUg/hfhlDT4pJDuQmLvLB9Kyyx5BfAY2o2SbYt9
 XrDOKqGpUpwc6ytqDBx7LLukr/SrEfgOGFxKyrV+IvMofnBRbGsDIYCG9P0v4AxQxB49Gyb08cT
 1I23qzgqyDp4oJkfjqxWbzJZ/VVRsN4tCUoLrHKYQ/x9zKZVd0u5CuFN4bocGRMKJ0nnmJd5ORm
 0XgaL2nkWXSJwS8cE8q/T2QEPJfp59fLpp4T9XUxYtm/NtcGBbmOHVvb/fyrrVp3lfabiIJuv7m
 DlEExYQAhUKlP7ymp/Fbvb3LFP6pyPBbmhA0T0wTekg0FRXlYpc3uk1i9CqHdV7sewZL1+G+JTJ
 hDtRw5S0qVRi/ZQ==
X-Developer-Key: i=jlefkowi@akamai.com; a=openpgp;
 fpr=0A16656922183B84523BB1C4D2CA7E0CE3C134B5
X-Endpoint-Received: by B4 Relay for jlefkowi@akamai.com/default with auth_id=1357
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Adds Data Fabric based bandwidth metrics for Amd Zen 4 and Zen 5 to
amd_metrics.py as well as the required CXL events to data-fabric.json on
Zen 5 processors.

This patch series is split up into three patches:

1. perf jevents: add Zen 4/5 PCIe DMA bandwidth metrics
- reads are device reads from host memory
- writes are device writes into host memory
- each direction is reported in total
- only Zen 4 splits the local and remote reads as Zen 5 has combined
  local_or_remote events, which are used to help reduce multiplexing

2. perf jevents: add Zen 5 data fabric CXL bandwidth events
- adds local_or_remote (combined) read|write data bandwidth events for
  CXL link 0-3, corresponding to Coherent Station CS12-15

3. perf jevents: add Zen 5 CXL metrics
- adds cxl link read total, write total, and total bandwidth across all
  four links to Zen 5 processors

Signed-off-by: Jacob Lefkowitz <jlefkowi@akamai.com>
---
Jacob Lefkowitz (3):
      perf jevents: add Zen 4/5 PCIe DMA BW metrics
      perf jevents: add Zen 5 data fabric CXL BW events
      perf jevents: add Zen 5 CXL BW metrics

 tools/perf/pmu-events/amd_metrics.py               | 157 +++++++++++++++++++++
 .../pmu-events/arch/x86/amdzen5/data-fabric.json   |  64 +++++++++
 2 files changed, 221 insertions(+)
---
base-commit: b7ff10b9ddec8da75304c40fe4abf1ee4f9f0a43
change-id: 20261119-b4-pcie-and-cxl-metrics-a818251cd376

Best regards,
-- 
Jacob Lefkowitz <jlefkowi@akamai.com>

