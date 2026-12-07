From: Lawrence Lin <deduce@gmail.com>
Subject: [PATCH RFC 0/2] kprobes, module/kallsyms: speed up large-module
 symbol lookups
Date: Mon, 07 Dec 2026 01:51:34 -0600
Message-Id: <20261207-kprobes-mod-kallsyms-poc-v1-0-0964708222f3@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMywrCMBAAf6Xs2YUmgqFeBT/Aa/GQbje69pGQV
 VFK/92oxxmYWUA5CyvsqwUyP0UlzgXMpgK6+vnCKH1hsLXdGVs7HFKOHStOscfBj6O+J8UUCbf
 OeTIhNJ4aKHnKHOT1W7dwOh7g/Jf66G5M9+8U1vUDyue+8IEAAAA=
X-Change-ID: 20261207-kprobes-mod-kallsyms-poc-377ac1ff9ac9
To: Naveen N Rao <naveen@kernel.org>, 
 "David S. Miller" <davem@davemloft.net>, 
 Masami Hiramatsu <mhiramat@kernel.org>, 
 Luis Chamberlain <mcgrof@kernel.org>, Petr Pavlu <petr.pavlu@suse.com>, 
 Daniel Gomez <da.gomez@kernel.org>, Sami Tolvanen <samitolvanen@google.com>, 
 Aaron Tomlin <atomlin@atomlin.com>
Cc: linux-kernel@vger.kernel.org, linux-trace-kernel@vger.kernel.org, 
 linux-modules@vger.kernel.org, Lawrence Lin <deduce@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796629894; l=3338;
 i=deduce@gmail.com; s=default; h=from:subject:message-id;
 bh=k3cURplXSNgeoU9vCyCISELBq8RGXrAK44O8FEkuisU=;
 b=SDAAiGNfXY2QYesilitsd0Be37dJFKpJmrzpepi0MIEpKM8aukhy8M3rg+N3uzv6g6Pb3FWpv
 RbagLBqAxR1CrGFvKMMaDlbmxtcNmRDOWysWucf07jLkFWiIXK3xOwe
X-Developer-Key: i=deduce@gmail.com; a=ed25519;
 pk=Ws6hmG/zoco3lMoykbeaYjo9S7a6sDddQY8EALjp9cM=
X-Endpoint-Received: by B4 Relay for deduce@gmail.com/default with auth_id=1106
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Registering kprobes against large modules such as amdgpu (69,780
symbols on a Ryzen 3 3200U system running Linux 7.3.6) spends most of
its time linearly scanning mod->kallsyms->symtab. On that machine,
writing 500 probes to kprobe_events took 3.92 s (7.85 ms/probe) with
the module prefix and 200 probes took 2.64 s (13.22 ms/probe) without
it. Each registration can hit module kallsyms through
trace_kprobe_address(), __within_notrace_func(), _kprobe_addr(),
within_kprobe_blacklist(), and is_cfi_preamble_symbol().

Patch 1 returns early from within_kprobe_blacklist() when the target
address falls in a module that has no blacklist entries. Patch 2 adds a
lazy RCU index (address and name arrays of u32 symtab indices) to
core_kallsyms, populated on a workqueue on the first lookup of a live
module with more than 64 symbols, so module load adds no sorting or
allocation overhead when symbols are never queried.

On v7.4-rc6 in virtme-ng (4 CPUs, non-LOCKDEP config) with a 32,768
function module (65,550 kallsyms entries):

  kallsyms microbenchmark (2,000 lookups, warm):
    kallsyms_lookup_name("bigmod:<sym>"): 318,899 -> 14,292 ns/op (22.3x)
    kallsyms_lookup_name("<sym>"):        317,457 ->  4,359 ns/op (72.8x)
    lookup_symbol_name(addr):              64,093 ->    159 ns/op (403.1x)
    (2,000/2,000 address/name round-trip checks matched)

  kprobe_events registration:
    cold mod  n=100 :  334.93 ms (3.35 ms/probe) ->  197.22 ms (1.97 ms/probe)
    warm mod  n=500 : 1488.82 ms (2.98 ms/probe) ->  832.81 ms (1.67 ms/probe)
    warm mod  n=2000: 6169.39 ms (3.08 ms/probe) -> 3395.00 ms (1.70 ms/probe)
    warm bare n=500 : 1654.80 ms (3.31 ms/probe) ->  887.35 ms (1.77 ms/probe)
    rmmod bigmod    : 17.05 to 24.24 ms -> 15.71 to 23.33 ms

Tested with LOCKDEP and PROVE_RCU enabled: ftracetest test.d/kprobe/
passed 27/27, and 8 insmod/kprobe/rmmod cycles (including immediate rmmod
after triggering lazy indexing) finished with zero kernel warnings. W=1
builds cleanly on modified files with MODULES=n and with KALLSYMS=n.

Feedback I would appreciate on this RFC:
1. Embedding kallsyms_idx_work and kallsyms_idx_state in struct module
   adds ~40 bytes per loaded module. Would allocating a temporary work
   wrapper on demand be preferred even though it adds a small GFP_ATOMIC
   path or falls back when OOM?
2. Keeping index construction on a work item lets any RCU reader trigger
   it without sleeping, while a batch sees a brief window of linear
   lookups until the worker finishes. Is that tradeoff reasonable, or
   would a synchronous helper for process-context callers make sense?

Signed-off-by: Lawrence Lin <deduce@gmail.com>
---
Lawrence Lin (2):
      kprobes: skip suffix blacklist lookup when module has no blacklist
      module/kallsyms: lazily index core_kallsyms by address and name

 include/linux/module.h   |   6 ++
 kernel/kprobes.c         |  14 +++
 kernel/module/internal.h |   2 +
 kernel/module/kallsyms.c | 247 ++++++++++++++++++++++++++++++++++++++++++++++-
 kernel/module/main.c     |   2 +
 5 files changed, 270 insertions(+), 1 deletion(-)
---
base-commit: 292ac9b693fa0ccb541abb54c60a8507507ce364
change-id: 20261207-kprobes-mod-kallsyms-poc-377ac1ff9ac9

Best regards,
--  
Lawrence Lin <deduce@gmail.com>

