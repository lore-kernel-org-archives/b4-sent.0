From: moongomon <moongomon@proton.me>
Subject: [PATCH RFC 0/5] delaytop: rank tasks across the full /proc scan
Date: Thu, 24 Dec 2026 22:41:28 -0800
Message-Id: <20261224-delaytop-full-scan-v1-0-382b64f85d05@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIABgQLmsC/yWMQQrCMBBFr1Jm7YAdJKBbwQO4lS4mydRGYloyq
 Sild7fR5Xv8/xZQyUEUTs0CWV5Bw5g2aHcNuIHTXTD4jYH2ZFqiA3qJ/CnjhP0cI6rjhIYMH70
 nMtbAdpyy9OH9i97gejlD95c624e4UnN1ZlkFbebkhqqerEUyrOsXKCasVJQAAAA=
X-Change-ID: 20261224-delaytop-full-scan-626a9dd226b6
To: Andrew Morton <akpm@linux-foundation.org>, 
 Wang Yaxin <wang.yaxin@zte.com.cn>, Fan Yu <fan.yu9@zte.com.cn>
Cc: linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798180889; l=3086;
 i=moongomon@proton.me; s=moongomon; h=from:subject:message-id;
 bh=uQJx/Vf4QBkaDOXnDRHqdDbBrHYv4bfFAtETbZ2FB8Q=;
 b=/S9At72PplyjJ/ngPR2q4XogYzl0my1Hzn88NuF4BUnX/A0/vc+cxDE7GhufWJQL2Y+tvGY9A
 o6YWZ3aHtMeC/P+u+H+V5ncPWK6i4XY4pIuo1UqfCwTg8TZ8+MasGW+
X-Developer-Key: i=moongomon@proton.me; a=ed25519;
 pk=i7+pRzIcoe7nyAa7gS+ISDSXTIMydkvbEziZ7A9ZhlY=
X-Endpoint-Received: by B4 Relay for moongomon@proton.me/moongomon with auth_id=1976
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

delaytop stops at the first 1000 successful samples even though -P
limits the displayed rows. This can hide the busiest task for the
chosen delay metric.

Patch 1 scans all visible PIDs in bounded space. Patch 2 checks
for quit during a terminal scan. These can be reviewed separately
from the optimizations in patches 3-5. I would welcome feedback
on the cost of the full scan, and in particular on the lookup
order in patch 3.

For -P 20 with 5000 sleepers in a single-vCPU Linux 7.0.13 QEMU
TCG guest, the median times in milliseconds were:

                    PID queries   comm opens    Scan    Quit
  Before                   1000         1000     273     232
  Patches 1-2              5052         5052    1120      29
  Patches 1-5              5052          162     408      18

The builds ran in rotating order for six two-scan trials. Scan
time is measured from opendir() to closedir(), excluding final
sorting and output. Quit time covers six separate trials from
queuing q or Q on a pseudo-terminal just before the first PID
query to process exit. Output went to a file. With 500 sleepers,
the corresponding scan times were 143, 135 and 60 ms.

A separate end-to-end test used -P 1000 -o with 5000 sleepers.
Median elapsed times over six runs after warm-up were 344 ms
before the series, 1495 ms with patches 1-2 and 1349 ms with
patches 1-5. These timings include startup, sorting, output to
/dev/null and exit. The original stops at 1000 successful samples.

The complete ranking still takes more time on large systems than
stopping early. Skipping comm reads saves nothing if every score
improves on the cutoff. Opening comm after the taskstats request
can also affect sampling and diagnostics as processes exit. A PID
whose name is inaccessible may still cost a request even if its
score is too low to try reading the name.

Guest tests recovered late tasks sorted by average CPU delay on
Linux 6.12 and by peak CPU delay on Linux 6.17 and 7.0. Tests also
included full-sort comparisons, simulated failures, short reads,
and interactive input. The figures above are emulated timings.
Bare-metal full scans were not tested.

OpenAI Codex was asked to investigate missing results, compare
ranking methods, reduce scan and quit latency, and review the
changes. It wrote the code, tests and messages, ran the experiments
and reviewed the results.

---
moongomon (5):
      tools/accounting/delaytop: rank tasks beyond the first 1000
      tools/accounting/delaytop: check for quit while scanning /proc
      tools/accounting/delaytop: skip comm lookups below the top N
      tools/accounting/delaytop: read comm without a stdio stream
      tools/accounting/delaytop: reuse the sender PID for netlink requests

 tools/accounting/delaytop.c | 218 +++++++++++++++++++++++++++++---------------
 1 file changed, 144 insertions(+), 74 deletions(-)
---
base-commit: 19ccdec18fd37b0d8444f1eccf231f2e344450a2
change-id: 20261224-delaytop-full-scan-626a9dd226b6

Best regards,
--  
moongomon <moongomon@proton.me>

