From: Lawrence Lin <deduce@gmail.com>
Subject: [PATCH RFC v2 0/2] ftrace: Validate module records with checked
 build-time symbol hints
Date: Sun, 27 Dec 2026 00:47:48 -0600
Message-Id: <20261227-ftrace-mod-weak-rfc2-v2-0-07fc86074f69@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMywrCQAxFf6VkbbBGqOJW8APciotMmmmjdCqZ+
 oDSf7fV5Tnce0bI6qYZDsUIri/L1qcZaFWAtJwaRatnBiqp2hDtMA7Ootj1Nb6V7+hRCLkK+y1
 FKSUwzNeHa7TPL3uB8+kI17/Mz3BTGZbgMgucFYNzknZRvVtjad1xHtRhmr551awlnQAAAA==
X-Change-ID: 20261227-ftrace-mod-weak-rfc2-a6b832fc0cba
To: Steven Rostedt <rostedt@goodmis.org>, 
 Masami Hiramatsu <mhiramat@kernel.org>, 
 Mathieu Desnoyers <mathieu.desnoyers@efficios.com>, 
 Nathan Chancellor <nathan@kernel.org>, Nicolas Schier <nsc@kernel.org>, 
 Mark Rutland <mark.rutland@arm.com>, Luis Chamberlain <mcgrof@kernel.org>, 
 Petr Pavlu <petr.pavlu@suse.com>, Daniel Gomez <da.gomez@kernel.org>, 
 Sami Tolvanen <samitolvanen@google.com>, Aaron Tomlin <atomlin@atomlin.com>
Cc: linux-kernel@vger.kernel.org, linux-trace-kernel@vger.kernel.org, 
 linux-kbuild@vger.kernel.org, linux-modules@vger.kernel.org, 
 Lawrence Lin <deduce@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798354069; l=4507;
 i=deduce@gmail.com; s=default; h=from:subject:message-id;
 bh=2Sbn3UqZvcgNiUA8kGO4D1AFlzhu9RrsR65n+mgNrZc=;
 b=TIa3U60P4Wlb3BrKyejuvhlMQ83CF2WMjMocZ4jnLc44zpXzZBnFBB4ZNyBxHxBnwwIiLnazn
 PXfBHGhqaEIAEcAgSqL3WAJx9qQ+S3FQgRmYaTA5s2mQjtxWYXZ72Lf
X-Developer-Key: i=deduce@gmail.com; a=ed25519;
 pk=Ws6hmG/zoco3lMoykbeaYjo9S7a6sDddQY8EALjp9cM=
X-Endpoint-Received: by B4 Relay for deduce@gmail.com/default with auth_id=1106
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This follows the build-time RFC discussion with Steven Rostedt.
The first RFC removed overridden weak entries at build time and skipped
the enable-time check. That was incorrect for modules whose local function
symbols are stripped afterwards.

Steven proposed a build-time section listing the exceptional functions
and keeping the kallsyms lookup for those records. A sparse weak-only
list cannot detect ordinary local functions removed by a later strip.
This prototype adds positive function-symbol hints so the kernel can
verify that the common records still have a usable nearby symbol.

Patch 1 extends scripts/sorttable with an x86-64 module mode and stores a
four-byte STT_FUNC ordinal per __mcount_loc entry. Patch 2 verifies those
hints against the actual loaded symbols before call-site sorting.
Any mismatch uses the existing mainline validation. Zero hints request
a full lookup, bounded to 32 entries before falling back to mainline's
sorted table. Records and call-site NOP conversion remain unchanged.

The per-site table is a design choice for discussion. Compared with a
sparse weak-function table it costs four bytes per call site on disk.
For the tested 52-module configuration, 50,705 sites add 202,820 bytes of
table payload. The table is non-ALLOC and is discarded after module load.
The ordinal lookup array and exception list are also temporary.

On mainline a79543c10b20, x86-64 GCC, virtme-ng with 4 vCPUs and 8 GiB
RAM on starship, median of 10 warm-cache loads with the same config
except CONFIG_FTRACE_MODULE_HINTS, including hint verification time

                      mainline       RFC v2
  amdgpu init+enable   16.638 ms       6.219 ms
  amdgpu enable        10.791 ms       0.061 ms
  xfs init+enable       6.088 ms       1.624 ms
  kvm init+enable       1.853 ms       0.775 ms
  amdgpu insmod       152.128 ms     142.839 ms

The kernels carry timing instrumentation. The RFC kernel also logs the
selected validation path outside the timed init and enable intervals.
The patches do not contain that instrumentation. These measurements
describe warm-cache loads and are not a cold-boot benchmark.

All 185 selftest outcomes match, with 90 pass, 0 fail, 9 unresolved and
86 unsupported tests. Normal, --strip-debug and --strip-unneeded KVM
record lists match mainline exactly. Stripped amdgpu lists also match.
There are no kernel warnings in either configuration.

Missing, truncated, invalid-index, all-zero and reordered hint data use
the fallback. External module weak overrides and module load/unload with
function tracing active were tested. Changed objects build cleanly with
W=1 with the feature both enabled and disabled. Both signed-off patches
pass checkpatch with zero errors and zero warnings.

This remains an x86-64 RFC prototype. Other architectures, livepatch,
Clang, allocation-failure injection and BTF integration are untested.
The per-site format and the 32-entry threshold need maintainer review.

Changes since RFC v1
- Preserve all call sites and the mainline validity decision.
- Check hints against the loaded symbols to handle later stripping.
- Use scripts/sorttable instead of a separate mod-weak-mcount tool.
- Make the feature opt-in and retain the mainline fallback.

This implementation and its local verification scripts were developed
with OpenAI Codex assistance. The task was to follow the maintainer's
build-time direction while preserving stripped-module behavior.

Previous RFC
https://lore.kernel.org/all/20261212-ftrace-mod-weak-buildtime-v1-0-65531f7459df@gmail.com/

Design discussion
https://lore.kernel.org/all/20261215155952.40471032@gandalf.local.home/
https://lore.kernel.org/all/20261216103549.2be70931@gandalf.local.home/

---
Lawrence Lin (2):
      scripts/sorttable: Generate symbol hints for module ftrace call sites
      ftrace: Validate module records using checked build-time symbol hints

 include/linux/ftrace.h    |  15 ++++--
 kernel/module/main.c      |  20 ++++++--
 kernel/trace/Kconfig      |  10 ++++
 kernel/trace/ftrace.c     | 117 +++++++++++++++++++++++++++++++++++++-----
 scripts/Makefile.modfinal |   9 ++++
 scripts/sorttable.c       | 126 ++++++++++++++++++++++++++++++++++++++++++++++
 6 files changed, 277 insertions(+), 20 deletions(-)
---
base-commit: a79543c10b2022bbe6bc557a4c2f945f3b959e9e
change-id: 20261227-ftrace-mod-weak-rfc2-a6b832fc0cba

Best regards,
--  
Lawrence Lin <deduce@gmail.com>

