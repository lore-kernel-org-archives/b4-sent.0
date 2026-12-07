From: Lawrence Lin <deduce@gmail.com>
Subject: [PATCH v3 0/2] ftrace: Drop weak function locations of modules
 when loading them
Date: Sun, 06 Dec 2026 22:19:13 -0600
Message-Id: <20261206-ftrace-mod-bsearch-v3-0-2c94043621d6@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/32NzQ6CMBAGX8X07Jp2y5+efA/jobRbqBFqWiQaw
 rtL8cLBeNlkkm9nJhYpOIrstJtYoNFF5/sF5H7HdKv6hsCZhRlyLATnEuwQlCbovIE6kgq6hVx
 mqipyLIlytjw+Aln3WqWX65fjs76RHpIpLVoXBx/ea3UUafc3MAoQcERCa9BU3Npz0yl3P2jfs
 RQYcavIfioQOGhhqJRU4nK3inmeP5ccuk8JAQAA
X-Change-ID: 20261003-ftrace-mod-bsearch-534a86527ee5
To: Steven Rostedt <rostedt@goodmis.org>, 
 Masami Hiramatsu <mhiramat@kernel.org>, Mark Rutland <mark.rutland@arm.com>, 
 Mathieu Desnoyers <mathieu.desnoyers@efficios.com>, 
 Luis Chamberlain <mcgrof@kernel.org>, Petr Pavlu <petr.pavlu@suse.com>, 
 Daniel Gomez <da.gomez@kernel.org>, Sami Tolvanen <samitolvanen@google.com>
Cc: Aaron Tomlin <atomlin@atomlin.com>, Stanislaw Gruszka <stf_xl@wp.pl>, 
 David Laight <david.laight.linux@gmail.com>, 
 =?utf-8?q?Krzysztof_Wilczy=C5=84ski?= <kwilczynski@kernel.org>, 
 Yaxiong Tian <tianyaxiong@kylinos.cn>, Tiezhu Yang <yangtiezhu@loongson.cn>, 
 Mitch Hen Chez <mitch9654@gmail.com>, linux-modules@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-trace-kernel@vger.kernel.org, 
 Lawrence Lin <deduce@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796617201; l=4899;
 i=deduce@gmail.com; s=default; h=from:subject:message-id;
 bh=tP5Tqe068hZXSPvuCg95RD06oisaHDD4VUjYh2oB9+M=;
 b=mQ+eix8zFTX+YdP5YcZ3GJ99iDY1pFF7shHFFtkDAv3uCZpG8yLa9UMR6pn4xe4h3juY7xZK5
 ZweoZ9nbskmBRG7frJYByYGiWzf0+D4WkBP9y0DfKtnxBfvWkrs4gJP
X-Developer-Key: i=deduce@gmail.com; a=ed25519;
 pk=Ws6hmG/zoco3lMoykbeaYjo9S7a6sDddQY8EALjp9cM=
X-Endpoint-Received: by B4 Relay for deduce@gmail.com/default with auth_id=1106
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Loading a module calls test_for_valid_rec() for each of its ftrace
records, and each call scans the whole module symbol table. For amdgpu
that is 16821 records against about 67000 symbols, and it delays boot by
seconds on a small machine.

v1 kept the per-record check and made it a binary search. Steve replied
that the check could go if it no longer finds anything [1]. It still does
for modules [2], so v2 took the approach proposed there: as commit
ef378c3b8233 ("scripts/sorttable: Zero out weak functions in mcount_loc
table") does for vmlinux at build time, the weak function locations of a
module are zeroed before its records are created, and
ftrace_module_enable() no longer checks each record. Patch 1 adds a
module helper that walks the symbols find_kallsyms_symbol() resolves to,
which also works while the module is still unformed. Patch 2 uses it in
ftrace_process_locs().

Since v2, ftrace/for-next queued commit 976c208caaf2 ("ftrace: Speed up
module enable by binary searching module symbols"), which takes the v1
approach of collecting and sorting a module's symbol addresses to
accelerate ftrace_module_enable(). This v3 is rebased onto
ftrace/for-next (976c208caaf2): Patch 1 is updated for commit
db91da8f0518 ("module/kallsyms: Rename is_mapping_symbol() to
is_ignored_kernel_symbol()"), and Patch 2 replaces 976c208caaf2's
enable-time symbol array and check with zeroing weak function locations
at ftrace_process_locs() time, removing ftrace_mod_syms and the invalid
placeholders left in available_filter_functions (a net deletion in
kernel/trace/ftrace.c).

On a Ryzen 3 3200U (x86_64, v7.2.5, three boots each; measured on v1/v2):

                                  unpatched      v1      v2
  amdgpu initialized at              6.19 s  2.03 s  2.00 s
  kernel boot (systemd-analyze)      6.65 s  2.48 s  2.46 s
  modprobe radeon, median of 5       137 ms   70 ms   64 ms
  modprobe nouveau, median of 5      457 ms  125 ms  118 ms
  __ftrace_invalid_address___            18      18       0

Of the 6484 modules of that x86_64 distribution build, only kvm.ko has
weak function locations (18 of 249503 locations in total); the same holds
for ppc64le_defconfig (kvm.ko, 4 with clang and 3 with gcc). Other than
those entries, available_filter_functions is unchanged.

The rule differs slightly from test_for_valid_rec(): a location is kept
when any symbol of the module lies at most FTRACE_MCOUNT_MAX_OFFSET before
it, without checking that the symbol is in the same module memory region.
The two can only differ when a symbol of another memory region lies that
close before a location, that is, when two regions are at most
FTRACE_MCOUNT_MAX_OFFSET bytes apart.

Tested on x86_64 with IBT, ftrace/for-next (976c208caaf2, v7.4-rc4 base)
with and without this series, under virtme-ng: the ftrace selftests (159
passed, 0 failed, the same 3 unresolved, 15 unsupported and 2 xfailed
cases on both), all eight livepatch selftests, and loading kvm_amd (1510
kvm records and 18 __ftrace_invalid_address___ entries on
ftrace/for-next; 1492 kvm records and 0 invalid entries with v3). Built at
W=1 without new warnings for ppc64le (clang with patchable function
entry and out-of-line stubs, gcc with MPROFILE_KERNEL), ppc32 (pmac32),
arm64, which does not define FTRACE_MCOUNT_MAX_OFFSET, and x86_64 without
modules. powerpc is build tested only.

[1] https://lore.kernel.org/all/20261004050904.06a5ecab@fedora/
[2] https://lore.kernel.org/all/20261004170600.1541723-1-deduce@gmail.com/

---
Changes in v3:
- Rebase onto ftrace/for-next (976c208caaf2), adapting patch 1 to commit
  db91da8f0518 ("module/kallsyms: Rename is_mapping_symbol() to
  is_ignored_kernel_symbol()") (Steve) and dropping 976c208caaf2's
  enable-time symbol table copy and binary search in patch 2.
- Link to v2: https://patch.msgid.link/20261004-ftrace-mod-bsearch-v2-0-c1de73e72e73@gmail.com

Changes in v2:
- Zero weak function locations of modules before records are created,
  instead of looking every record up at load time (Steve).
- Add module_kallsyms_on_each_addr() to the module code (new patch 1)
  rather than reading the module symbol table from ftrace.
- Add the module maintainers.
- Link to v1: https://patch.msgid.link/20261003-ftrace-mod-bsearch-v1-1-92e2fd2d80ff@gmail.com

---
Lawrence Lin (2):
      module: Add module_kallsyms_on_each_addr()
      ftrace: Drop weak function locations of modules when loading them

 include/linux/module.h   |  10 +++
 kernel/module/kallsyms.c |  44 +++++++---
 kernel/trace/ftrace.c    | 204 ++++++++++++++++-------------------------------
 3 files changed, 115 insertions(+), 143 deletions(-)
---
base-commit: 976c208caaf22187bb19c0efbccc73da86961584
change-id: 20261003-ftrace-mod-bsearch-534a86527ee5

Best regards,
--  
Lawrence Lin <deduce@gmail.com>

