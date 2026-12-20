From: Alireza Haghdoost <haghdoost@uber.com>
Subject: [PATCH 0/5] perf data: Add --to-pprof conversion support
Date: Sat, 19 Dec 2026 19:36:09 -0800
Message-Id: <20261219-perf-data-pprof-v1-0-c5c33b07f64d@uber.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMMQ6DMAxA0asgz7VEglwEV6k6pIlTzACRA6gS4
 u6EMr7h/x0yq3CGvtpBeZMs81RgHhX4wU1fRgnFYGv7NNZ0mFgjBrc4TEnniI0LRJ6oJUtQqqQ
 c5fc/vt638/oZ2S/XBo7jBJ+D1lpzAAAA
X-Change-ID: 20261219-perf-data-pprof-3ad55c557525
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=3740; i=haghdoost@uber.com;
 h=from:subject:message-id; bh=HcTU1xglRXBBGZ3bf/jxn4Fvo9HMOxWvRj1DUfLgCRU=;
 b=owEBiQJ2/ZANAwAIAVNlBDxl2ALYAcsmYgBrJ042XYRW4XFB9dNdUgi8rCErPvYViMyG6rDY3
 SxJkdtTtG2JAk8EAAEIADkWIQS5+sFL3gX/8PrA0S1TZQQ8ZdgC2AUCaydONhsUgAAAAAAEAA5t
 YW51MiwyLjUrMS4xMiwwLDMACgkQU2UEPGXYAtgCcg//SxchfAuChK794ssyPu5qxvP2DLqoEGe
 NgjjrRfINOsogWLz31IRwdmU2KlvaVcHssukOt+z/bhAdvl/nIuTF9SrpGBaQSNg8UuHhM9ZSPb
 Q3TktwVLzGm5JM+YKHtS4EBBrQvWxIxlPFjoE0xjEEIlfpfnJUkEKizThfPpwyy2pSm6GDkAL+9
 edEcC0VR3SNn4Fw0M+knyMATYSTLM/QhvNVI2BXypmecUyXkW7zqOjYWShDjnrAagCWO/0AEY1Z
 a8MI0oCz0N63un2scN9opImRCqLJSAvbDBgM6dg9IYswGOzY6XDGCzUvfgggSsg8jFdr6wqQxzV
 CfB1KIi89SngjKdybBSDv4AFpDX89gtIpD7I/m8f/E71fRa0uj9qErzXIJEWS3eN9mgA9YovAJD
 1fI3hXQZ/1PJltIO00pAZro0iQ9d2DQrCwjKAwdBd/oJRvAe9o0o8t/qOXN0RU7gbS/R1gTjuiZ
 ZUMOSCLYR3g6L09G3J5tqN/TrtVsqygr8U9Cxlp2aE9V47X+/CH1gcM5oArF4F+ih0ZvOkLeOIK
 xySYvjK2P5x30i8IbCzY5CLFw/MZuyGAs/ELKOgtEZ9irpt2reO9dRE7QQHFTW1uVcpVLdEGJOO
 aHPWGj4rYkA6lKNiLNicG7wz6xNPdDEGr782eVrcJ9fAaimAw9Xk=
X-Developer-Key: i=haghdoost@uber.com; a=openpgp;
 fpr=B9FAC14BDE05FFF0FAC0D12D5365043C65D802D8
X-Endpoint-Received: by B4 Relay for haghdoost@uber.com/default with auth_id=764
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds --to-pprof to perf data convert, producing compact,
compressed symbolized profiles without emitting or parsing text. It
uses the standard pprof format and perf's existing zlib support, with
no new external library dependencies.

Motivation
----------
Moving a profile to another machine or sharing it with someone else
usually means choosing between two extremes:

  - Binary, unsymbolized data: perf.data, including perf record -z,
    stores samples compactly but needs the sampled binaries for
    symbolization elsewhere. perf archive can package those binaries,
    but they can add hundreds of MiB to over a GiB for large C++ apps.

  - Symbolized text: perf script and perf report --stdio resolve
    symbols where the binaries are available, but repeat full symbol
    names in verbose output. Deep or template-heavy C++ call stacks can
    expand to tens of MiB, and downstream text parsing costs CPU,
    memory and maintenance effort.

The missing middle is compact, compressed, binary symbolized output.
With --to-pprof, perf data convert resolves available symbols,
deduplicates strings and stacks, and compresses the result with zlib.
Downstream pipelines need neither text parsing nor the sampled binaries
to use the resolved symbols. Choosing the standard pprof format also
lets existing tools consume the output directly.

Results
-------
For a 60-second multi-process capture with 45,073 samples, perf script
produced 51.2 MiB of text in 25.65 seconds and perf archive produced
an 873.7 MiB uncompressed bundle. The pprof output was 768.0 KiB,
cutting conversion time to 2.28 seconds (68x smaller and 11x faster
than default perf script).

On the same capture, --lazy-load-symbols further reduced conversion
time to 2.08 seconds and peak memory from 332.2 MiB to 182.0 MiB, with
identical pprof output. The sample and period totals matched perf
report --stdio.

Usage
-----
  perf data convert -i perf.data --to-pprof=profile.pb.gz
  perf record -F 99 -g -o - -- ./workload | \
      perf data convert -i - --to-pprof=- > profile.pb.gz
  go tool pprof -top profile.pb.gz

Builds were checked with GCC, Clang and NO_ZLIB=1, all with WERROR=1.
The series was also verified with ASan and UBSan, and checkpatch
reported no errors or code warnings across the series.

Signed-off-by: Alireza Haghdoost <haghdoost@uber.com>
---
Alireza Haghdoost (5):
      perf util: Add minimal protobuf wire writer for pprof
      perf test: Add unit test for pprof protobuf wire writer
      perf data: Add --to-pprof conversion support
      perf data: Add --lazy-load-symbols option to perf data convert
      perf test: Add shell test for perf data convert --to-pprof

 tools/perf/Documentation/perf-data.txt             |  13 +
 tools/perf/builtin-data.c                          |  27 +-
 tools/perf/tests/Build                             |   1 +
 tools/perf/tests/builtin-test.c                    |   1 +
 tools/perf/tests/pprof-proto.c                     | 216 +++++
 .../tests/shell/test_perf_data_converter_pprof.sh  | 124 +++
 tools/perf/tests/tests.h                           |   1 +
 tools/perf/util/Build                              |   2 +
 tools/perf/util/data-convert-pprof.c               | 875 +++++++++++++++++++++
 tools/perf/util/data-convert.h                     |   5 +
 tools/perf/util/pprof-proto.c                      | 229 ++++++
 tools/perf/util/pprof-proto.h                      |  41 +
 12 files changed, 1531 insertions(+), 4 deletions(-)
---
base-commit: fa2e9e0dc1aa2df3815889cea0307bf73abc50a7
change-id: 20261219-perf-data-pprof-3ad55c557525

Best regards,
--  
Alireza Haghdoost <haghdoost@uber.com>

