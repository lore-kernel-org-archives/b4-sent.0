From: Pavee Zheng <pavee.zheng@gmail.com>
Subject: [PATCH bpf v2 0/2] bpf: Preserve tracing helper restrictions
 across tail calls
Date: Wed, 30 Dec 2026 12:46:32 +0800
Message-Id: <20261230-patch-fix-kern2-bpf-dpath-tailcall-v2-0-d8c26c947e6b@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/5WOzQ6CMBCEX4Xs2TV0+Qn15HsYDqUstIpA2ko0h
 He34BN4nJkvM7OCZ2fZwyVZwfFivZ3GKOiUgDZq7BltGzVQSqUgkjiroA129o0PdiNhM3fYRtN
 gUHbQahhQpCyzKpdVyQSxaHYc+WPkBpGH+mf6V3NnHfb6HTPWh8l9jiuLOOB/VheBKeqcS1WIT
 CpZXPtnzM56ekK9bdsXhZ/IqesAAAA=
X-Change-ID: 20261229-patch-fix-kern2-bpf-dpath-tailcall-10e9384986e2
To: Alexei Starovoitov <ast@kernel.org>, 
 Daniel Borkmann <daniel@iogearbox.net>, Andrii Nakryiko <andrii@kernel.org>, 
 Eduard Zingerman <eddyz87@gmail.com>, 
 Kumar Kartikeya Dwivedi <memxor@gmail.com>, 
 Martin KaFai Lau <martin.lau@linux.dev>, Song Liu <song@kernel.org>, 
 Yonghong Song <yonghong.song@linux.dev>, Jiri Olsa <jolsa@kernel.org>, 
 Emil Tsalapatis <emil@etsalapatis.com>, 
 Ihor Solodrai <ihor.solodrai@linux.dev>, 
 John Fastabend <john.fastabend@gmail.com>, KP Singh <kpsingh@kernel.org>, 
 Matt Bobrowski <matt@bobrowski.net>, Steven Rostedt <rostedt@goodmis.org>, 
 Masami Hiramatsu <mhiramat@kernel.org>, 
 Mathieu Desnoyers <mathieu.desnoyers@efficios.com>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>, 
 Shuah Khan <shuah@kernel.org>
Cc: bpf@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-trace-kernel@vger.kernel.org, netdev@vger.kernel.org, 
 linux-kselftest@vger.kernel.org, Pavee Zheng <pavee.zheng@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798606066; l=4721;
 i=pavee.zheng@gmail.com; s=20261203; h=from:subject:message-id;
 bh=HCdiMCmJ2phf+ECr8Fw12fkXGgGtmRfAzDCbiO/mLiY=;
 b=3aOk+dKRVq61H/6MCLbrmDF1K/7RqLrYlJd+SdmOL9xMghGU8O1nvRCbWZ+s4XaINg6dvIp0H
 +Xr2jdAVe98DCxRxUs0OFnvnzZLwWR6aor+ql5kTPnKUDmS7Oo9wZNY
X-Developer-Key: i=pavee.zheng@gmail.com; a=ed25519;
 pk=tKWX/JHvHgKJscWsVefc3+t39eSysVDI8/ZkQl1Rlyo=
X-Endpoint-Received: by B4 Relay for pavee.zheng@gmail.com/20261203 with auth_id=1729
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit 98ff9cff0b94 ("bpf: Compare what a hook tells next to its
prototype at tail calls") tightened tail-call compatibility via
bpf_prog_hook_key(), but kernel-targeted non-iterator tracing programs
still share a single key (0). Two tracing programs attached to different
kernel functions with the same prototype can therefore still share a
PROG_ARRAY and bypass attach-target-specific helper restrictions
enforced by bpf_d_path_allowed() and bpf_sk_storage_tracing_allowed()
(also noted earlier in [1]).

Patch 1 exports both predicates (with inline stubs for disabled
Kconfigs), switches them to check the immutable saved_dst_ctx_type
instead of dst_prog for lockless post-attach safety, and encodes both
permissions in bpf_prog_hook_key(). Patch 2 adds tailcalls selftests
covering direct map-update, 2-hop non-calling bridge, reverse load-time
rejection, valid cross-target sharing, and post-attach/post-detach
dst_prog hook-key invariance.

[1] https://lore.kernel.org/all/sashiko-outbox-232540@kernel.org/

---
Stable queueing note:
Per Documentation/bpf/bpf_devel_QA.rst, Cc: stable is omitted from the
commit message; please consider queuing Patch 1 for stable trees. Note
that Patch 1 builds on bpf_prog_hook_key() from commit 98ff9cff0b94
("bpf: Compare what a hook tells next to its prototype at tail calls")
in v7.4, so older stable branches will need that commit as a
prerequisite or a small backport adjustment in
__bpf_prog_map_compatible(), and Patch 2 uses filp_close_sync() from
commit 3a00ecc89069 ("bpf: Allow bpf_d_path() from filp_close_sync()")
in v7.4.

Testing & disclosure:
- Drafted and tested with assistance from an AI coding assistant.
- Built and booted arm64 in QEMU (CONFIG_KASAN=y, CONFIG_PROVE_LOCKING=y,
  CONFIG_DEBUG_ATOMIC_SLEEP=y, CONFIG_DEBUG_INFO_BTF=y).
- Unpatched bpf/master (base-commit below) reproduced all 6 negative
  bypass assertions (direct map-update, 2-hop bridge, and reverse
  load-time paths for both bpf_d_path and bpf_sk_storage).
- Patched v2 kernel passed targeted test_progs (-t tailcalls -t d_path
  -t sk_storage_tracing: 3/50 PASSED, 0 SKIPPED, 0 FAILED) with clean
  dmesg.
- Additionally rebuilt fs/open.o with -fno-inline-small-functions
  -fno-inline-functions (disassembly verified __arm64_sys_close calls
  out-of-line filp_close_sync()) and re-ran the same targeted test_progs
  in QEMU (3/50 PASSED, 0 SKIPPED, 0 FAILED, clean dmesg).
- W=1 clean on kernel/bpf/core.o, kernel/trace/bpf_trace.o, and
  net/core/bpf_sk_storage.o across full config and 4 Kconfig matrix
  combinations (CONFIG_BPF_EVENTS=n, CONFIG_NET=n with BPF_EVENTS=y,
  CONFIG_BPF_SYSCALL=n, and minimal BPF_SYSCALL without NET/BPF_EVENTS).
- Scope note: only arm64 was built and booted locally, test_progs was
  built for the three suites above without bpf_testmod.ko (not used by
  them), and the GCC BPF (bpf-gcc) flavor was not built locally.

Changes in v2:
- Patch 1: Check immutable prog->aux->saved_dst_ctx_type instead of
  prog->aux->dst_prog in bpf_d_path_allowed() and
  bpf_sk_storage_tracing_allowed() to avoid an unlocked read of dst_prog
  concurrent with bpf_tracing_prog_attach() (reported by Sashiko review).
- Patch 2: Tighten the my_pid capture window in
  test_tailcall_tracing_d_path() and clear my_pid before
  bpf_link__destroy(link) so closing link->fd cannot overwrite d_path_buf
  when filp_close_sync() is not inlined into close(2) (reported by
  Sashiko review and observed on s390x CI).
- Patch 2: Target tc_bpf2bpf / subprog_tc instead of tailcall_bpf2bpf2 /
  subprog_tail in test_tailcall_tracing_dst_prog() so the subtest loads
  under the GCC BPF test_progs flavor without LD_ABS in a subprog
  (reported by BPF CI AI review and observed in GCC BPF CI).
- Link to v1: https://patch.msgid.link/20261229-patch-fix-kern2-bpf-dpath-tailcall-v1-0-c4e6a5139a95@gmail.com

---
Pavee Zheng (2):
      bpf: Include tracing helper permissions in bpf_prog_hook_key()
      selftests/bpf: Test tracing helper permissions across tail calls

 include/linux/bpf.h                                |  18 ++
 kernel/bpf/core.c                                  |   9 +-
 kernel/trace/bpf_trace.c                           |   4 +-
 net/core/bpf_sk_storage.c                          |   4 +-
 tools/testing/selftests/bpf/prog_tests/tailcalls.c | 329 +++++++++++++++++++++
 .../selftests/bpf/progs/tailcall_tracing_helpers.c | 139 +++++++++
 6 files changed, 497 insertions(+), 6 deletions(-)
---
base-commit: 204d9a62039b78714199e4e77b03d07618af1f3e
change-id: 20261229-patch-fix-kern2-bpf-dpath-tailcall-10e9384986e2

Best regards,
--  
Pavee Zheng <pavee.zheng@gmail.com>

