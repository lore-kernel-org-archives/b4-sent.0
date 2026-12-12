From: Jim Cromie <jim.cromie@gmail.com>
Subject: [PATCH v6 0/5] jump_label, x86, dyndbg: Batch multi-key static
 branch updates
Date: Sat, 12 Dec 2026 15:47:26 -0700
Message-Id: <20261212-jump-batch-261128-v6-0-3c6a1664e80e@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/23QQW6DMBAF0KtYXjNoZrCNzSr3qLpwsB0clRBBi
 lpF3L0KqlqE2H7pvxn9p5zimOMkG/GUY5zzlIebbIQphGw7f7tEyEE2QjKyIWIL18/+Dmf/aDv
 4TShYF6IxdZWULIS8jzHlr9V8ey+E7PL0GMbv9cRMr3TVsEKDpJG5JKfQWQME19yX7Tj0OZ4uv
 c8fZTv08oXM/FckYnfwxsyAcCbLLrBil3AvVP8CozoSKkBgH4LX2utQ015QW+FoilkBgo3Bxrp
 KLoR6L+iNQHQkaECovVa+DZFT8lthWZYfr9Og/7EBAAA=
X-Change-ID: 20261128-jump-batch-261128-1d89de6673f4
To: Thomas Gleixner <tglx@kernel.org>, Ingo Molnar <mingo@redhat.com>, 
 Borislav Petkov <bp@alien8.de>, Dave Hansen <dave.hansen@linux.intel.com>, 
 x86@kernel.org, "H. Peter Anvin" <hpa@zytor.com>, 
 Peter Zijlstra <peterz@infradead.org>, Josh Poimboeuf <jpoimboe@kernel.org>, 
 Jason Baron <jbaron@akamai.com>, Alice Ryhl <aliceryhl@google.com>, 
 Steven Rostedt <rostedt@goodmis.org>, Ard Biesheuvel <ardb@kernel.org>, 
 Andrew Morton <akpm@linux-foundation.org>, 
 Jim Cromie <jim.cromie@gmail.com>
Cc: linux-kernel@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797115651; l=12883;
 i=jim.cromie@gmail.com; s=20260203; h=from:subject:message-id;
 bh=QaWBFLbzALy0tLnJOYltFQIQG1sdHBVsRH8Zbo0cfaA=;
 b=sb1BFy6tO/rAef8CeTuFlYAEhxwZQIQrAXv5iMD7C/pUwBjITTwdZmRsVyBrBbaPxvsaMJ3Xe
 zhcWUAA+W7OBWzk+uw8vpNGbKyPsMCCj6EZY3xabgj6r7COU2BwBXXB
X-Developer-Key: i=jim.cromie@gmail.com; a=ed25519;
 pk=C6E5ODlPQo7ZBynATXH9wg7K6HxP0pIXyf4s38Qw0XE=
X-Endpoint-Received: by B4 Relay for jim.cromie@gmail.com/20260203 with auth_id=958
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Batching multi-key static branch updates cuts dynamic-debug toggle
wall-clock times by 5-6x on idle bare-metal desktops (2.5-4.9x under 2x
CPU load, 28-62x in a contended VM) while slashing system-wide
text-poke CAL IPIs by ~234-253x (v7.4-rc6, non-lockdep, 5-run medians):

1. Ryzen 9 6900HX (8c/16t, 8,487 sites incl. 3,166 amdgpu; load = 32 dd):

  Workload              Base (CAL / ms)  Batched (CAL / ms)  Wall   IPI
  ---------------------------------------------------------------------
  amdgpu +p (idle)      142k /  58.5 ms   610 /  11.6 ms     5.0x  234x
  amdgpu -p (idle)      142k /  65.0 ms   609 /  12.1 ms     5.4x  234x
  amdgpu +p/-p 1x idle  285k / 122.6 ms  1.2k /  21.5 ms     5.7x  246x
  amdgpu +p/-p 4x idle 1.14M / 423.6 ms  4.6k /  77.0 ms     5.5x  249x
  "+p ; -p" all (idle)  748k / 283.6 ms  3.1k /  49.0 ms     5.8x  242x
  amdgpu +p (load)      142k / 151.6 ms   590 /  34.7 ms     4.4x  242x
  amdgpu -p (load)      142k / 129.8 ms   590 /  43.3 ms     3.0x  242x
  amdgpu +p/-p 1x load  285k / 183.5 ms  1.1k /  68.4 ms     2.7x  252x
  amdgpu +p/-p 4x load 1.14M / 622.6 ms  4.5k / 251.4 ms     2.5x  253x
  "+p ; -p" all (load)  748k / 416.0 ms  3.1k / 151.1 ms     2.8x  244x

  (* amdgpu +p/-p = "module amdgpu +p ; module amdgpu -p" 1x / 4x)

2. Ryzen 9 3900X (12c/24t, 4,802 sites; load = 48 dd):

  Workload              Base (CAL / ms)  Batched (CAL / ms)  Wall   IPI
  ---------------------------------------------------------------------
  "+p ; -p" (idle)      638k / 118.6 ms  2.7k /  19.3 ms     6.2x  234x
  "+p ; -p" (load 48)   638k / 229.4 ms  2.7k /  46.9 ms     4.9x  237x

3. 8-vCPU virtme-ng (v7.4-rc6, 2,004 sites; load = 16 dd):

  Workload              Base (CAL / ms)  Batched (CAL / ms)  Wall   IPI
  ---------------------------------------------------------------------
  "+p" (idle)          39.7k /  44.6 ms   288 /  15.7 ms     2.8x  138x
  "-p" (idle)          39.7k /  43.7 ms   285 /  16.1 ms     2.7x  139x
  "+p;-p" 1x (idle)    79.3k /  80.4 ms   445 /  25.3 ms     3.2x  178x
  "+p;-p" 4x (idle)   316.8k / 311.1 ms  1.5k /  86.6 ms     3.6x  216x
  "+p" (load)          39.7k / 154.2 ms   285 /  41.4 ms     3.7x  139x
  "-p" (load)          39.7k / 153.7 ms   277 /  42.5 ms     3.6x  143x
  "+p;-p" 1x (load)    79.3k / 276.8 ms   442 /  69.1 ms     4.0x  179x
  "+p;-p" 4x (load)   316.7k / 851.3 ms  1.4k / 261.0 ms     3.3x  219x

4. 4-vCPU virtme-ng under syscall load (v7.4-rc6, 8 dd workers, 3-run
   medians, CONFIG_PROVE_LOCKING=y vs =n):

  Workload              Base (CAL / ms)  Batched (CAL / ms)  Wall   IPI
  ---------------------------------------------------------------------
  "+p;-p" (lockdep=y)  34.2k / 220.9 ms   262 /  76.6 ms     2.9x  130x
  "+p;-p" (lockdep=n)  32.6k / 177.4 ms   263 /  19.3 ms     9.2x  124x
  modprobe amdgpu +p   26.3k /  8.42 s   3.6k /  8.33 s      1.0x  7.3x

Bare-metal CAL counts match the theoretical floor
ceil(N / 256) * 3 * (CPUs - 1) per toggle within ~2%, and batching keeps
wall time nearly flat as CPUs scale (8 -> 16 vCPUs idle: baseline "+p"
doubles 33 -> 60 ms while patched stays at 5.7 -> 6.9 ms).

Why this happens:

Enabling or disabling many static keys currently patches one key at a
time, sending 3 cross-CPU text-poke IPIs per key to every online CPU.
Even if kernel/jump_label.c defers arch_jump_label_transform_apply()
across a batch of static keys, x86's smp_text_poke_batch_add() flushes
whenever a poke address arrives below the tail entry (~1.93 entries per
batch in dyndbg descriptor order) and hides its 256-entry flush
boundaries from jump_label.c.

This series updates all three layers so static_key_batch guards
transparently coalesce static_key_{enable,disable,slow_inc,slow_dec}
{,_cpuslocked}() calls:

1. x86/alternatives (1/5): Keep text_poke_array.vec[] sorted on insert
   via binary search and memmove() so unordered multi-key callers fill
   the batch while pre-sorted ftrace pokes stay on the one-comparison
   tail-append fastpath. Flush first on duplicate addresses to preserve
   the sorted/unique invariant for __inline_bsearch().

2. x86/jump_label (2/5): Split smp_text_poke_batch_try_add() out of
   smp_text_poke_batch_add() and return its status from
   arch_jump_label_transform_queue() so jump_label_queue restarts
   alongside text_poke_array on boundary hits.

3. jump_label (3/5): Add static_key_batch_begin/end{,_cpuslocked}() and
   their DEFINE_LOCK_GUARD_0(static_key_batch{,_cpuslocked}) guards. Track
   batch_owner so static_key_*() calls skip re-locking, queue their
   pokes, defer -1 -> 1 until __jump_label_finish(), and flush early on
   same-batch revisits, while keeping _cpuslocked() out-of-line with
   lockless fast paths and exports intact.

4. dyndbg (4/5..5/5): Hoist ddebug_lock, scoped_guard(static_key_batch)
   into ddebug_exec_queries() to coalesce static branch updates across
   sub-queries, and batch classmap bitmap and multi-token symbolic
   writes in ddebug_apply_class_bitmap() and
   param_set_dyndbg_classnames().

Two follow-up series have been prototyped on top of this work (noted
here because they reuse 1/5 and 3/5's batch_owner pattern directly,
showing the infrastructure pays off beyond dyndbg):

1. Pattern reuse (static_call_batch and tracepoint_batch): applies the
   same sorted text_poke_array (1/5) and batch_owner design to inline
   static calls and tracepoints, cutting CAL IPIs and wall time
   substantially (4-vCPU virtme-ng under syscall load, v7.4-rc6):

  Workload              Base (CAL / ms)  Batched (CAL / ms)  Wall   IPI
  ---------------------------------------------------------------------
  events/enable=1      29.2k / 317.5 ms   445 / 102.2 ms     3.1x 65.6x
  events/enable=0      29.3k / 238.6 ms   427 /  49.7 ms     4.8x 68.7x
  modprobe i915        22.1k /  1.61 s    585 /  1.03 s      1.6x 37.8x
  modprobe xe          14.1k /  1.30 s   1.1k /  0.92 s      1.4x 12.4x
  modprobe amdgpu +p   26.3k /  8.42 s   1.4k /  6.46 s      1.3x 19.5x

2. Direct API reuse: wraps existing multi-key callers in
   static_key_batch / static_key_batch_cpuslocked (netfilter hook
   tables, sched_ext, sched/topology, mm/vmscan, net rps/xps, resctrl);
   these only coalesce ~2-5 toggles per batch, so they yield small-N
   IPI/latency savings rather than 100x reductions.

Verification & Tooling Disclosure:

1. On v5 (v7.4-rc6): booted 8-vCPU virtme-ng
   (CONFIG_PROVE_LOCKING=y, CONFIG_STATIC_KEYS_SELFTEST=y, and
   test_dynamic_debug classmap multi-token writes), plus bare-metal
   boot and A/B benchmarks on 8c/16t Ryzen 9 6900HX and 12c/24t Ryzen 9
   3900X, with 0 lockdep, WARN, or dmesg errors. Prior v3 testing also
   covered 10 Kconfig combinations incl. CONFIG_KASAN=y, !CONFIG_MODULES,
   and CONFIG_TEST_STATIC_KEYS=m.

2. Ran tools/testing/selftests/ftrace/ftracetest test.d/ftrace/ in
   8-vCPU virtme-ng on v5: 25 passed, 0 failed, 0 skipped.

3. Peter Zijlstra suggested the batch_owner / static_key_batch guard
   design in 3/5. AI coding assistants (Gemini CLI / Antigravity /
   Claude) assisted with the commit split, the binary-search insertion
   sort in 1/5, queue-limit sync in 2/5, v4 cleanups, and virtme-ng
   verification; all code and commit messages were reviewed and tested
   by the author.

---
Changes in v6:

1. Clarify the 3/5 commit message to explain the existing single-key vs.
   batched key->enabled protocol and fix the 0-site key description
   (keys with no queued pokes complete -1 -> 1 immediately without
   queuing in jump_label_queue[]; Sashiko v5 review). No code changes
   since v5.

- Link to v5: https://lore.kernel.org/r/20261211-jump-batch-261128-v5-0-7a54acde2ffa@gmail.com

Changes in v5:

1. Add lockdep_assert_held(&text_mutex) in smp_text_poke_batch_try_add()
   (2/5, Sashiko v4 review).

2. Immediately clear -1 -> 1 in jump_label_queue_key() for 0-site keys,
   and track jump_label_pokes_queued so empty batches and
   MODULE_STATE_GOING skip arch_jump_label_transform_apply() /
   text_mutex / IPIs (3/5, Sashiko v4 review).

3. Use a stack query buffer with ddebug_exec_query() directly in
   ddebug_apply_class_bitmap() (5/5, Sashiko v4 review).

4. Tighten 1/5 ("apply queued pokes to kernel text") and 5/5 commit
   messages (adversarial pre-submission review).

- Link to v4: https://lore.kernel.org/r/20261208-jump-batch-261128-v4-0-8ed8e73f9dd7@gmail.com

Changes in v4:

1. Rework 0/5 to lead with user-visible wall-clock timings and concrete
   workloads (Andrew Morton), including fresh v7.4-rc6 bare-metal 16c
   and 24c desktop measurements alongside contended VM timings. Also fix
   v3's 4-cycle table row (756 CAL / 419x exceeded the 256-entry batch
   theoretical ceiling due to a mismatched run; re-measured on v4 as
   1,417 CAL / 213x IPI, 3.9x wall time).

2. Drop batch_depth and recursive batching in 3/5 (Peter Zijlstra),
   keep static_key_*_cpuslocked() out-of-line with EXPORT_SYMBOL_GPL()
   and lockless fast paths preserved, and document the static_key_batch
   caller contract (Sashiko).

3. Drop kmalloc(PAGE_SIZE) and multi-query string formatting in 5/5:
   take ddebug_lock and static_key_batch directly in
   ddebug_apply_class_bitmap() around ddebug_exec_query(), and batch
   multi-token writes in param_set_dyndbg_classnames() (Sashiko).

4. Tighten 1/5..3/5 and 5/5 commit messages (Sashiko / author review).
- Link to v3: https://lore.kernel.org/r/20261204-jump-batch-261128-v3-0-2adda55a5d71@gmail.com

Changes in v3:

1. Address Steven Rostedt's review on 1/5 (keep tpl assignment after
   declarations and drop untouched signature line breaks) and rewrite
   series changelogs in plain prose with 1.-indexed spaced lists and no
   "What's Unchanged" sections.

2. Rework jump_label batching per Peter Zijlstra: drop the separate
   @apply plumbing patch (v2 3/7), static_key_{enable,disable}_queued(),
   and STATIC_KEY_TRANS_DISABLE (-2). Track batch_owner (with nesting
   for _cpuslocked() callers) under cpus_read_batch_lock and
   jump_label_batch_lock guards so static_key_{enable,disable,
   slow_inc,slow_dec}() calls coalesce inside guard(static_key_batch)(),
   flushing when revisiting an already-queued key or loading a module.

3. Serialize static_key_disable() on jump_label_mutex when observing -1
   instead of firing a false WARN_ON_ONCE() and returning early
   (Sashiko review on v2 4/7).

4. Fold v2 5/7 and 7/7 into one dyndbg patch (4/5) that hoists
   ddebug_lock and scoped_guard(static_key_batch) directly to
   ddebug_exec_queries(), avoiding temporary batching churn in
   ddebug_change().

5. Bail out on negative returns from ddebug_apply_class_bitmap() in
   param_set_dyndbg_classnames() and param_set_dyndbg_classes() without
   updating *dcp->bits or *dcp->lvl (Sashiko review on v2 6/7).
- Link to v2: https://lore.kernel.org/r/20261129-jump-batch-261128-v2-0-b1829d2429f0@gmail.com

Changes in v2:

1. CC x86, jump_label, ftrace, and dyndbg maintainers across the full
   series.

2. Split the combined v1 patch into single-purpose commits ordered
   x86 -> jump_label -> dyndbg, with mechanical @apply plumbing
   isolated in 3/7.

3. Drop all EXPORT_SYMBOL_GPL() exports on the queued static-key API
   (core-only).

4. Drop pr_debug() instrumentation from arch/x86/kernel/alternative.c.

5. Replace deferred sort() with binary-search insertion sort in
   smp_text_poke_batch_add() so vec[] stays sorted and duplicate-free
   at all times without touching smp_text_poke_batch_finish().

6. Propagate queue-full return from x86's
   arch_jump_label_transform_queue() so multi-site keys do not
   desynchronize the 256-site text_poke_array from the 256-key
   jump_label queue.
- Link to v1: https://lore.kernel.org/lkml/20260306015022.1940986-1-jim.cromie@gmail.com/

---
Jim Cromie (5):
      x86/alternatives: Keep text-poke batch sorted on insert
      x86/jump_label: Sync arch_jump_label_transform_queue() with batch limit
      jump_label: Add static_key_batch API
      dyndbg: Batch static branch updates across queries
      dyndbg: Batch classmap param bit-changes

 arch/x86/include/asm/text-patching.h |   1 +
 arch/x86/kernel/alternative.c        |  82 +++++++--
 arch/x86/kernel/jump_label.c         |   6 +-
 include/linux/jump_label.h           |  40 ++++-
 kernel/jump_label.c                  | 339 +++++++++++++++++++++++++++--------
 lib/dynamic_debug.c                  | 140 ++++++++++-----
 6 files changed, 463 insertions(+), 145 deletions(-)
---
base-commit: 292ac9b693fa0ccb541abb54c60a8507507ce364
change-id: 20261128-jump-batch-261128-1d89de6673f4

Best regards,
-- 
Jim Cromie <jim.cromie@gmail.com>

