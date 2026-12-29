From: Pavee Zheng <pavee.zheng@gmail.com>
Date: Tue, 29 Dec 2026 11:37:28 +0800
Subject: [PATCH bpf 2/2] selftests/bpf: Test tracing helper permissions
 across tail calls
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-patch-fix-kern2-bpf-dpath-tailcall-v1-2-c4e6a5139a95@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798515447; l=17024;
 i=pavee.zheng@gmail.com; s=20261203; h=from:subject:message-id;
 bh=GHnL440+gRlEKFGe0fWdfmV+7sTXDxXuWtrdyO/+7vY=;
 b=uAuttRRlHQ0qVIv9yYLWNzTMgTyZYtxUo7CuPJN1VpIdbkOuICsz46XPFJ08qYZg9mcwHhEUx
 bN00zNUOKmEASrtDk+dj+nphc2xPEKTNOeGqTUDIBVchsFuQlofPY1x
X-Developer-Key: i=pavee.zheng@gmail.com; a=ed25519;
 pk=tKWX/JHvHgKJscWsVefc3+t39eSysVDI8/ZkQl1Rlyo=
X-Endpoint-Received: by B4 Relay for pavee.zheng@gmail.com/20261203 with auth_id=1729
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add tailcalls subtests verifying that BPF_PROG_TYPE_TRACING programs
attached to kernel functions with identical prototypes cannot share a
BPF_MAP_TYPE_PROG_ARRAY when their bpf_d_path() or bpf_sk_storage_*()
helper permissions differ, and that valid sharing keeps working:

- tailcall_tracing_d_path: reject sharing between fexit/filp_close_sync
  and fexit/filp_close across direct map-update, 2-hop non-calling
  bridge, and reverse load-time orders, while verifying that
  fentry/filp_close_sync can still tail-call fentry/filp_close and
  resolve "/dev/null" via bpf_d_path().
- tailcall_tracing_sk_storage: reject sharing between
  fentry/bpf_sk_storage_free and fentry/sk_free across direct
  map-update, 2-hop non-calling bridge, and reverse load-time orders,
  while verifying that regular fentry programs with matching permissions
  (bpf_fentry_test7/bpf_fentry_test8) can still share a PROG_ARRAY and
  execute.
- tailcall_tracing_dst_prog: verify that BPF-prog-targeted tracing
  programs keep an attachment-invariant hook key across attach and
  detach after dst_prog is cleared.

Signed-off-by: Pavee Zheng <pavee.zheng@gmail.com>
---
 tools/testing/selftests/bpf/prog_tests/tailcalls.c | 327 +++++++++++++++++++++
 .../selftests/bpf/progs/tailcall_tracing_helpers.c | 139 +++++++++
 2 files changed, 466 insertions(+)

diff --git a/tools/testing/selftests/bpf/prog_tests/tailcalls.c b/tools/testing/selftests/bpf/prog_tests/tailcalls.c
index 88d223110ecd..8b1acbda004c 100644
--- a/tools/testing/selftests/bpf/prog_tests/tailcalls.c
+++ b/tools/testing/selftests/bpf/prog_tests/tailcalls.c
@@ -1,5 +1,7 @@
 // SPDX-License-Identifier: GPL-2.0
 #include <unistd.h>
+#include <fcntl.h>
+#include <sys/syscall.h>
 #include <test_progs.h>
 #include <network_helpers.h>
 #include "tailcall_poke.skel.h"
@@ -17,6 +19,15 @@
 #include "tailcall_callback.skel.h"
 #include "tailcall_bpf2bpf2.skel.h"
 #include "tailcall_bpf2bpf_fexit.skel.h"
+#include "tailcall_tracing_helpers.skel.h"
+
+#ifndef __NR_close_range
+#ifdef __alpha__
+#define __NR_close_range 546
+#else
+#define __NR_close_range 436
+#endif
+#endif
 
 /* test_tailcall_1 checks basic functionality by patching multiple locations
  * in a single program for a single tail call slot with nop->jmp, jmp->nop
@@ -2065,6 +2076,316 @@ static void test_tailcall_large_stack(void)
 	tailcall_large_stack__destroy(skel);
 }
 
+static int load_tracing_helper_prog(const char *prog_name, int reuse_map_fd,
+				    bool use_sk_storage, int tgt_prog_fd,
+				    const char *tgt_func,
+				    struct tailcall_tracing_helpers **out_skel,
+				    struct bpf_program **out_prog)
+{
+	struct tailcall_tracing_helpers *skel;
+	struct bpf_program *prog;
+	int err;
+
+	skel = tailcall_tracing_helpers__open();
+	if (!ASSERT_OK_PTR(skel, "tracing_helpers_open"))
+		return -ENOMEM;
+
+	prog = bpf_object__find_program_by_name(skel->obj, prog_name);
+	if (!ASSERT_OK_PTR(prog, prog_name)) {
+		err = -ENOENT;
+		goto err_out;
+	}
+
+	bpf_program__set_autoload(prog, true);
+	if (!use_sk_storage)
+		bpf_map__set_autocreate(skel->maps.sk_stg_map, false);
+
+	if (tgt_prog_fd >= 0) {
+		err = bpf_program__set_attach_target(prog, tgt_prog_fd, tgt_func);
+		if (!ASSERT_OK(err, "set_attach_target"))
+			goto err_out;
+	}
+
+	if (reuse_map_fd >= 0) {
+		err = bpf_map__reuse_fd(skel->maps.prog_array, reuse_map_fd);
+		if (!ASSERT_OK(err, "reuse_prog_array"))
+			goto err_out;
+	}
+
+	err = tailcall_tracing_helpers__load(skel);
+	if (err)
+		goto err_out;
+
+	*out_skel = skel;
+	if (out_prog)
+		*out_prog = prog;
+	return 0;
+
+err_out:
+	tailcall_tracing_helpers__destroy(skel);
+	return err;
+}
+
+static void check_tracing_tailcall_mismatch(const char *caller_name,
+					    const char *callee_name,
+					    const char *bridge_name,
+					    bool use_sk_storage)
+{
+	struct tailcall_tracing_helpers *caller_skel = NULL, *callee_skel = NULL;
+	struct tailcall_tracing_helpers *bridge_skel = NULL, *rev_skel = NULL;
+	struct bpf_program *callee_prog = NULL, *bridge_prog = NULL;
+	int err, key = 0, map_fd = -1, callee_fd, bridge_fd;
+
+	/*
+	 * Map-update path: caller owns prog_array; inserting a callee with
+	 * different helper permissions must fail with -EINVAL.
+	 */
+	err = load_tracing_helper_prog(caller_name, -1, false, -1, NULL,
+				       &caller_skel, NULL);
+	if (!ASSERT_OK(err, "caller_load"))
+		goto out;
+
+	err = load_tracing_helper_prog(callee_name, -1, use_sk_storage, -1, NULL,
+				       &callee_skel, &callee_prog);
+	if (!ASSERT_OK(err, "callee_load"))
+		goto out;
+
+	callee_fd = bpf_program__fd(callee_prog);
+	err = bpf_map_update_elem(bpf_map__fd(caller_skel->maps.prog_array),
+				  &key, &callee_fd, BPF_ANY);
+	ASSERT_EQ(err, -EINVAL, "update_mismatch");
+
+	/*
+	 * 2-hop bridge path: bridge owns a second PROG_ARRAY holding callee,
+	 * does not call the restricted helper itself, and must still be
+	 * rejected when inserted into caller's PROG_ARRAY.
+	 */
+	err = load_tracing_helper_prog(bridge_name, -1, false, -1, NULL,
+				       &bridge_skel, &bridge_prog);
+	if (!ASSERT_OK(err, "bridge_load"))
+		goto out;
+
+	err = bpf_map_update_elem(bpf_map__fd(bridge_skel->maps.prog_array),
+				  &key, &callee_fd, BPF_ANY);
+	if (!ASSERT_OK(err, "update_bridge_to_callee"))
+		goto out;
+
+	bridge_fd = bpf_program__fd(bridge_prog);
+	err = bpf_map_update_elem(bpf_map__fd(caller_skel->maps.prog_array),
+				  &key, &bridge_fd, BPF_ANY);
+	ASSERT_EQ(err, -EINVAL, "update_bridge_mismatch");
+
+	/*
+	 * Reverse load-time path: callee sets map->owner first, then loading
+	 * caller reusing that PROG_ARRAY must fail with -EINVAL.
+	 */
+	map_fd = bpf_map_create(BPF_MAP_TYPE_PROG_ARRAY, NULL,
+				sizeof(__u32), sizeof(__u32), 1, NULL);
+	if (!ASSERT_OK_FD(map_fd, "prog_array_create"))
+		goto out;
+
+	err = bpf_map_update_elem(map_fd, &key, &callee_fd, BPF_ANY);
+	if (!ASSERT_OK(err, "update_owner_callee"))
+		goto out;
+
+	err = load_tracing_helper_prog(caller_name, map_fd, false, -1, NULL,
+				       &rev_skel, NULL);
+	ASSERT_EQ(err, -EINVAL, "load_mismatch");
+out:
+	if (map_fd >= 0)
+		close(map_fd);
+	tailcall_tracing_helpers__destroy(rev_skel);
+	tailcall_tracing_helpers__destroy(bridge_skel);
+	tailcall_tracing_helpers__destroy(callee_skel);
+	tailcall_tracing_helpers__destroy(caller_skel);
+}
+
+static void test_tailcall_tracing_d_path(void)
+{
+	struct tailcall_tracing_helpers *caller_skel = NULL, *callee_skel = NULL;
+	struct bpf_program *caller_prog = NULL, *callee_prog = NULL;
+	struct bpf_link *link = NULL;
+	int err, key = 0, prog_fd, fd = -1;
+
+	check_tracing_tailcall_mismatch("fexit_filp_close_sync",
+					"fexit_filp_close",
+					"fexit_filp_close_bridge",
+					false);
+
+	/*
+	 * Positive path: both fentry/filp_close_sync and fentry/filp_close
+	 * allow bpf_d_path() and share the same prototype, so cross-target
+	 * tail call must still succeed and return the expected path.
+	 */
+	err = load_tracing_helper_prog("fentry_filp_close_sync", -1, false,
+				       -1, NULL, &caller_skel, &caller_prog);
+	if (!ASSERT_OK(err, "fentry_caller_load"))
+		goto out;
+
+	err = load_tracing_helper_prog("fentry_filp_close", -1, false,
+				       -1, NULL, &callee_skel, &callee_prog);
+	if (!ASSERT_OK(err, "fentry_callee_load"))
+		goto out;
+
+	callee_skel->bss->my_pid = getpid();
+	prog_fd = bpf_program__fd(callee_prog);
+	err = bpf_map_update_elem(bpf_map__fd(caller_skel->maps.prog_array),
+				  &key, &prog_fd, BPF_ANY);
+	if (!ASSERT_OK(err, "update_d_path_match"))
+		goto out;
+
+	link = bpf_program__attach(caller_prog);
+	if (!ASSERT_OK_PTR(link, "attach_fentry_filp_close_sync"))
+		goto out;
+
+	fd = open("/dev/null", O_RDONLY);
+	if (!ASSERT_OK_FD(fd, "open_dev_null"))
+		goto out;
+
+	/*
+	 * filp_close_sync() may be inlined into close(2), so use
+	 * close_range(2), which calls it directly.
+	 */
+	err = syscall(__NR_close_range, (unsigned int)fd, (unsigned int)fd, 0u);
+	if (!ASSERT_OK(err, "close_range"))
+		goto out;
+	fd = -1;
+
+	bpf_link__destroy(link);
+	link = NULL;
+
+	ASSERT_EQ(callee_skel->bss->d_path_ret, sizeof("/dev/null"), "d_path_ret");
+	ASSERT_STREQ(callee_skel->bss->d_path_buf, "/dev/null", "d_path_buf");
+out:
+	bpf_link__destroy(link);
+	if (fd >= 0)
+		close(fd);
+	tailcall_tracing_helpers__destroy(caller_skel);
+	tailcall_tracing_helpers__destroy(callee_skel);
+}
+
+static void test_tailcall_tracing_sk_storage(void)
+{
+	struct tailcall_tracing_helpers *caller_skel = NULL, *callee_skel = NULL;
+	struct bpf_program *caller_prog = NULL, *callee_prog = NULL;
+	struct bpf_link *link = NULL;
+	int err, key = 0, prog_fd;
+
+	LIBBPF_OPTS(bpf_test_run_opts, topts);
+
+	check_tracing_tailcall_mismatch("fentry_bpf_sk_storage_free",
+					"fentry_sk_free",
+					"fentry_sk_free_bridge",
+					true);
+
+	/*
+	 * Positive path: two regular fentry targets with identical helper
+	 * permissions and prototype must still be able to share a PROG_ARRAY
+	 * and execute the tail call.
+	 */
+	err = load_tracing_helper_prog("fentry_test7", -1, false,
+				       -1, NULL, &caller_skel, &caller_prog);
+	if (!ASSERT_OK(err, "test7_load"))
+		goto out;
+
+	err = load_tracing_helper_prog("fentry_test8", -1, false,
+				       -1, NULL, &callee_skel, &callee_prog);
+	if (!ASSERT_OK(err, "test8_load"))
+		goto out;
+
+	prog_fd = bpf_program__fd(callee_prog);
+	err = bpf_map_update_elem(bpf_map__fd(caller_skel->maps.prog_array),
+				  &key, &prog_fd, BPF_ANY);
+	if (!ASSERT_OK(err, "update_regular_fentry_match"))
+		goto out;
+
+	link = bpf_program__attach(caller_prog);
+	if (!ASSERT_OK_PTR(link, "attach_fentry_test7"))
+		goto out;
+
+	err = bpf_prog_test_run_opts(bpf_program__fd(caller_prog), &topts);
+	if (!ASSERT_OK(err, "test_run_fentry_test7"))
+		goto out;
+
+	bpf_link__destroy(link);
+	link = NULL;
+
+	ASSERT_EQ(callee_skel->bss->test8_called, 1, "test8_called");
+out:
+	bpf_link__destroy(link);
+	tailcall_tracing_helpers__destroy(caller_skel);
+	tailcall_tracing_helpers__destroy(callee_skel);
+}
+
+static void test_tailcall_tracing_dst_prog(void)
+{
+	struct tailcall_tracing_helpers *caller_skel = NULL, *callee_skel = NULL;
+	struct tailcall_tracing_helpers *caller2_skel = NULL;
+	struct bpf_program *callee_prog = NULL;
+	struct tailcall_bpf2bpf2 *skel_tc = NULL;
+	struct bpf_link *link = NULL;
+	int err, key = 0, map_fd = -1, tgt_prog_fd, callee_fd;
+
+	skel_tc = tailcall_bpf2bpf2__open_and_load();
+	if (!ASSERT_OK_PTR(skel_tc, "tailcall_bpf2bpf2__open_and_load"))
+		return;
+
+	tgt_prog_fd = bpf_program__fd(skel_tc->progs.classifier_0);
+
+	err = load_tracing_helper_prog("fentry_dst_caller", -1, false,
+				       tgt_prog_fd, "subprog_tail",
+				       &caller_skel, NULL);
+	if (!ASSERT_OK(err, "dst_caller_load"))
+		goto out;
+
+	err = load_tracing_helper_prog("fentry_dst_callee", -1, false,
+				       tgt_prog_fd, "subprog_tail",
+				       &callee_skel, &callee_prog);
+	if (!ASSERT_OK(err, "dst_callee_load"))
+		goto out;
+
+	/*
+	 * Attaching clears callee->aux->dst_prog; its hook_key must stay
+	 * equal to saved_dst_ctx_type and remain compatible with a pre-attach
+	 * tracer targeting the same BPF subprog.
+	 */
+	link = bpf_program__attach_trace(callee_prog);
+	if (!ASSERT_OK_PTR(link, "attach_dst_callee"))
+		goto out;
+
+	callee_fd = bpf_program__fd(callee_prog);
+	err = bpf_map_update_elem(bpf_map__fd(caller_skel->maps.prog_array),
+				  &key, &callee_fd, BPF_ANY);
+	if (!ASSERT_OK(err, "update_dst_prog_post_attach"))
+		goto out;
+
+	/* Also verify post-detach reverse load-time compatibility. */
+	bpf_link__destroy(link);
+	link = NULL;
+
+	map_fd = bpf_map_create(BPF_MAP_TYPE_PROG_ARRAY, NULL,
+				sizeof(__u32), sizeof(__u32), 1, NULL);
+	if (!ASSERT_OK_FD(map_fd, "prog_array_create"))
+		goto out;
+
+	err = bpf_map_update_elem(map_fd, &key, &callee_fd, BPF_ANY);
+	if (!ASSERT_OK(err, "update_owner_dst_callee"))
+		goto out;
+
+	err = load_tracing_helper_prog("fentry_dst_caller", map_fd, false,
+				       tgt_prog_fd, "subprog_tail",
+				       &caller2_skel, NULL);
+	ASSERT_OK(err, "load_dst_caller_post_detach");
+out:
+	bpf_link__destroy(link);
+	if (map_fd >= 0)
+		close(map_fd);
+	tailcall_tracing_helpers__destroy(caller2_skel);
+	tailcall_tracing_helpers__destroy(caller_skel);
+	tailcall_tracing_helpers__destroy(callee_skel);
+	tailcall_bpf2bpf2__destroy(skel_tc);
+}
+
 void test_tailcalls(void)
 {
 	if (test__start_subtest("tailcall_1"))
@@ -2138,4 +2459,10 @@ void test_tailcalls(void)
 		test_tailcall_bpf2bpf_fexit_links();
 	if (test__start_subtest("tailcall_large_stack"))
 		test_tailcall_large_stack();
+	if (test__start_subtest("tailcall_tracing_d_path"))
+		test_tailcall_tracing_d_path();
+	if (test__start_subtest("tailcall_tracing_sk_storage"))
+		test_tailcall_tracing_sk_storage();
+	if (test__start_subtest("tailcall_tracing_dst_prog"))
+		test_tailcall_tracing_dst_prog();
 }
diff --git a/tools/testing/selftests/bpf/progs/tailcall_tracing_helpers.c b/tools/testing/selftests/bpf/progs/tailcall_tracing_helpers.c
new file mode 100644
index 000000000000..fb9caf89bdaa
--- /dev/null
+++ b/tools/testing/selftests/bpf/progs/tailcall_tracing_helpers.c
@@ -0,0 +1,139 @@
+// SPDX-License-Identifier: GPL-2.0
+#include <vmlinux.h>
+#include <bpf/bpf_helpers.h>
+#include <bpf/bpf_tracing.h>
+
+struct {
+	__uint(type, BPF_MAP_TYPE_PROG_ARRAY);
+	__uint(max_entries, 1);
+	__uint(key_size, sizeof(__u32));
+	__uint(value_size, sizeof(__u32));
+} prog_array SEC(".maps");
+
+struct {
+	__uint(type, BPF_MAP_TYPE_SK_STORAGE);
+	__uint(map_flags, BPF_F_NO_PREALLOC);
+	__type(key, int);
+	__type(value, int);
+} sk_stg_map SEC(".maps");
+
+pid_t my_pid;
+char d_path_buf[64];
+int d_path_ret;
+int test8_called;
+
+/*
+ * filp_close_sync() allows bpf_d_path() only in fentry, while filp_close()
+ * allows bpf_d_path() in both fentry and fexit. Both share the same prototype.
+ */
+SEC("?fexit/filp_close_sync")
+int BPF_PROG(fexit_filp_close_sync, struct file *file, void *id, int ret)
+{
+	bpf_tail_call(ctx, &prog_array, 0);
+	return 0;
+}
+
+SEC("?fexit/filp_close")
+int BPF_PROG(fexit_filp_close, struct file *file, void *id, int ret)
+{
+	char buf[64] = {};
+
+	bpf_d_path(&file->f_path, buf, sizeof(buf));
+	return 0;
+}
+
+/*
+ * Bridge candidate on filp_close() that does not call bpf_d_path() itself,
+ * only forwards via another PROG_ARRAY; must still be rejected to prevent
+ * 2-hop bypasses.
+ */
+SEC("?fexit/filp_close")
+int BPF_PROG(fexit_filp_close_bridge, struct file *file, void *id, int ret)
+{
+	bpf_tail_call(ctx, &prog_array, 0);
+	return 0;
+}
+
+SEC("?fentry/filp_close_sync")
+int BPF_PROG(fentry_filp_close_sync, struct file *file, void *id)
+{
+	bpf_tail_call(ctx, &prog_array, 0);
+	return 0;
+}
+
+SEC("?fentry/filp_close")
+int BPF_PROG(fentry_filp_close, struct file *file, void *id)
+{
+	if ((bpf_get_current_pid_tgid() >> 32) != my_pid)
+		return 0;
+
+	d_path_ret = bpf_d_path(&file->f_path, d_path_buf, sizeof(d_path_buf));
+	return 0;
+}
+
+/*
+ * bpf_sk_storage_free() forbids bpf_sk_storage_get/delete() to avoid
+ * recursion, while sk_free() allows them. Both share the same prototype.
+ */
+SEC("?fentry/bpf_sk_storage_free")
+int BPF_PROG(fentry_bpf_sk_storage_free, struct sock *sk)
+{
+	bpf_tail_call(ctx, &prog_array, 0);
+	return 0;
+}
+
+SEC("?fentry/sk_free")
+int BPF_PROG(fentry_sk_free, struct sock *sk)
+{
+	int *val;
+
+	val = bpf_sk_storage_get(&sk_stg_map, sk, NULL,
+				 BPF_SK_STORAGE_GET_F_CREATE);
+	if (val)
+		*val = 1;
+	return 0;
+}
+
+SEC("?fentry/sk_free")
+int BPF_PROG(fentry_sk_free_bridge, struct sock *sk)
+{
+	bpf_tail_call(ctx, &prog_array, 0);
+	return 0;
+}
+
+/*
+ * Regular tracing targets with identical helper permissions and prototype
+ * must still be able to share a PROG_ARRAY.
+ */
+SEC("?fentry/bpf_fentry_test7")
+int BPF_PROG(fentry_test7, struct bpf_fentry_test_t *arg)
+{
+	bpf_tail_call(ctx, &prog_array, 0);
+	return 0;
+}
+
+SEC("?fentry/bpf_fentry_test8")
+int BPF_PROG(fentry_test8, struct bpf_fentry_test_t *arg)
+{
+	test8_called = 1;
+	return 0;
+}
+
+/*
+ * BPF-prog-targeted tracing programs must keep an attachment-invariant
+ * hook_key after bpf_tracing_prog_attach() clears dst_prog.
+ */
+SEC("?fentry/subprog_tail")
+int BPF_PROG(fentry_dst_caller, struct sk_buff *skb)
+{
+	bpf_tail_call(ctx, &prog_array, 0);
+	return 0;
+}
+
+SEC("?fentry/subprog_tail")
+int BPF_PROG(fentry_dst_callee, struct sk_buff *skb)
+{
+	return 0;
+}
+
+char _license[] SEC("license") = "GPL";

-- 
Git-157)

