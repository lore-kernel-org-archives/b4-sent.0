From: Pavee Zheng <pavee.zheng@gmail.com>
Date: Tue, 29 Dec 2026 11:37:27 +0800
Subject: [PATCH bpf 1/2] bpf: Include tracing helper permissions in
 bpf_prog_hook_key()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-patch-fix-kern2-bpf-dpath-tailcall-v1-1-c4e6a5139a95@gmail.com>
References: <20261229-patch-fix-kern2-bpf-dpath-tailcall-v1-0-c4e6a5139a95@gmail.com>
In-Reply-To: <20261229-patch-fix-kern2-bpf-dpath-tailcall-v1-0-c4e6a5139a95@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798515447; l=5593;
 i=pavee.zheng@gmail.com; s=20261203; h=from:subject:message-id;
 bh=ZqoU2y0mridtXPmiqUYflSweH8xvY99DAOPD3m1IEBg=;
 b=FRr1uRoAxDPYPRTQ7sypBInBc7bYSIs6E6hnZ2WsZXWms0MPKJEd9cx/XPp0BP+F0mBERsU5+
 NdNWnoKbGK+AB1WZUqv2nIjp6IujFA/rkL6vCk6ynM8acxIFLFIvqIa
X-Developer-Key: i=pavee.zheng@gmail.com; a=ed25519;
 pk=tKWX/JHvHgKJscWsVefc3+t39eSysVDI8/ZkQl1Rlyo=
X-Endpoint-Received: by B4 Relay for pavee.zheng@gmail.com/20261203 with auth_id=1729
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

For non-iterator, non-tp_btf BPF_PROG_TYPE_TRACING programs attached to
kernel functions, bpf_prog_hook_key() currently returns 0 (the zeroed
saved_dst_ctx_type). As a result, two tracing programs attached to
different kernel functions with the same expected_attach_type and
attach_func_proto can share a BPF_MAP_TYPE_PROG_ARRAY and tail-call each
other even when the verifier granted attach-target-specific helpers to
only one of them.

Two .allowed() callbacks enforce per-hook restrictions on tracing
helpers:

- bpf_d_path() via bpf_d_path_allowed(): e.g., filp_close_sync() and
  filp_close() share the same prototype, but filp_close_sync() only
  allows bpf_d_path() in fentry, whereas filp_close() also allows it in
  fexit. An fexit/filp_close_sync program can tail-call into
  fexit/filp_close and invoke bpf_d_path() after fput_close_sync() may
  have freed file->f_path.
- bpf_sk_storage_get()/bpf_sk_storage_delete() via
  bpf_sk_storage_tracing_allowed(): bpf_sk_storage_free() and sk_free()
  share the same prototype, but bpf_sk_storage_free() forbids
  bpf_sk_storage_* helpers to prevent recursion during storage teardown
  (fentry) and post-free allocation/leaks on a dying struct sock in
  __sk_destruct() (fexit). An fentry/fexit program on
  bpf_sk_storage_free() can tail-call into sk_free() and bypass this
  restriction.

Export bpf_d_path_allowed() and bpf_sk_storage_tracing_allowed() (with
inline stubs when CONFIG_BPF_EVENTS or CONFIG_NET/CONFIG_BPF_SYSCALL are
disabled), guard both on saved_dst_ctx_type in addition to dst_prog so
post-attach callers stay safe after bpf_tracing_prog_attach() clears
dst_prog, and encode both permissions into the upper 32 bits of
bpf_prog_hook_key() for kernel-targeted non-iterator tracing programs.
Return saved_dst_ctx_type first when non-zero so tracers attached to BPF
programs keep a disjoint, attachment-invariant hook key.

Tracing programs targeting different kernel functions with matching
prototype and helper permissions continue to share a PROG_ARRAY as
before.

Fixes: 6e22ab9da793 ("bpf: Add d_path helper")
Fixes: 8e4597c627fb ("bpf: Allow using bpf_sk_storage in FENTRY/FEXIT/RAW_TP")
Signed-off-by: Pavee Zheng <pavee.zheng@gmail.com>
---
 include/linux/bpf.h       | 18 ++++++++++++++++++
 kernel/bpf/core.c         |  9 +++++++--
 kernel/trace/bpf_trace.c  |  4 ++--
 net/core/bpf_sk_storage.c |  4 ++--
 4 files changed, 29 insertions(+), 6 deletions(-)

diff --git a/include/linux/bpf.h b/include/linux/bpf.h
index 9530379258f1..f897830272a7 100644
--- a/include/linux/bpf.h
+++ b/include/linux/bpf.h
@@ -2776,6 +2776,24 @@ static inline bool map_type_contains_progs(struct bpf_map *map)
 bool bpf_prog_map_compatible(struct bpf_map *map, const struct bpf_prog *fp);
 int bpf_prog_calc_tag(struct bpf_prog *fp);
 
+#ifdef CONFIG_BPF_EVENTS
+bool bpf_d_path_allowed(const struct bpf_prog *prog);
+#else
+static inline bool bpf_d_path_allowed(const struct bpf_prog *prog)
+{
+	return false;
+}
+#endif
+
+#if defined(CONFIG_NET) && defined(CONFIG_BPF_SYSCALL)
+bool bpf_sk_storage_tracing_allowed(const struct bpf_prog *prog);
+#else
+static inline bool bpf_sk_storage_tracing_allowed(const struct bpf_prog *prog)
+{
+	return false;
+}
+#endif
+
 const struct bpf_func_proto *bpf_get_trace_printk_proto(void);
 const struct bpf_func_proto *bpf_get_trace_vprintk_proto(void);
 
diff --git a/kernel/bpf/core.c b/kernel/bpf/core.c
index 67397b3a3aec..d8435e537022 100644
--- a/kernel/bpf/core.c
+++ b/kernel/bpf/core.c
@@ -3032,8 +3032,13 @@ static u64 bpf_prog_hook_key(const struct bpf_prog *fp)
 {
 	if (IS_ENABLED(CONFIG_BPF_SYSCALL) && fp->aux->attach_btf_trace)
 		return btf_raw_tp_null_mask(fp);
-	if (fp->type == BPF_PROG_TYPE_TRACING && fp->expected_attach_type != BPF_TRACE_ITER)
-		return fp->aux->saved_dst_ctx_type;
+	if (fp->type == BPF_PROG_TYPE_TRACING &&
+	    fp->expected_attach_type != BPF_TRACE_ITER) {
+		if (fp->aux->saved_dst_ctx_type)
+			return fp->aux->saved_dst_ctx_type;
+		return ((u64)bpf_d_path_allowed(fp) << 32) |
+		       ((u64)bpf_sk_storage_tracing_allowed(fp) << 33);
+	}
 	if (fp->type == BPF_PROG_TYPE_TRACING || fp->type == BPF_PROG_TYPE_LSM)
 		return fp->aux->attach_btf_id;
 	return 0;
diff --git a/kernel/trace/bpf_trace.c b/kernel/trace/bpf_trace.c
index f2273a2120c6..babd713ce134 100644
--- a/kernel/trace/bpf_trace.c
+++ b/kernel/trace/bpf_trace.c
@@ -983,10 +983,10 @@ BTF_SET_START(btf_allowlist_d_path_fentry)
 BTF_ID(func, filp_close_sync)
 BTF_SET_END(btf_allowlist_d_path_fentry)
 
-static bool bpf_d_path_allowed(const struct bpf_prog *prog)
+bool bpf_d_path_allowed(const struct bpf_prog *prog)
 {
 	/* attach_btf_id is a function of the target program */
-	if (prog->aux->dst_prog)
+	if (prog->aux->dst_prog || prog->aux->saved_dst_ctx_type)
 		return false;
 
 	if (prog->type == BPF_PROG_TYPE_TRACING &&
diff --git a/net/core/bpf_sk_storage.c b/net/core/bpf_sk_storage.c
index 67288177492a..fee0e0c0f8ae 100644
--- a/net/core/bpf_sk_storage.c
+++ b/net/core/bpf_sk_storage.c
@@ -361,9 +361,9 @@ const struct bpf_func_proto bpf_sk_storage_delete_proto = {
 	.arg2_type	= ARG_PTR_TO_BTF_ID_SOCK_COMMON,
 };
 
-static bool bpf_sk_storage_tracing_allowed(const struct bpf_prog *prog)
+bool bpf_sk_storage_tracing_allowed(const struct bpf_prog *prog)
 {
-	if (prog->aux->dst_prog)
+	if (prog->aux->dst_prog || prog->aux->saved_dst_ctx_type)
 		return false;
 
 	/* Ensure the tracing program is not tracing

-- 
Git-157)

