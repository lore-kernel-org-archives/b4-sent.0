From: =?utf-8?q?Geyslan_Greg=C3=B3rio?= <gg@condado.dev>
Date: Mon, 07 Dec 2026 09:01:18 -0300
Subject: [PATCH bpf-next v2 3/3] selftests/bpf: Test weak typed ksyms
 without vmlinux BTF
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261207-libbpf-weak-typed-ksyms-no-vmlinux-btf-v2-3-92ae7ea3ed1a@condado.dev>
References: <20261207-libbpf-weak-typed-ksyms-no-vmlinux-btf-v2-0-92ae7ea3ed1a@condado.dev>
In-Reply-To: <20261207-libbpf-weak-typed-ksyms-no-vmlinux-btf-v2-0-92ae7ea3ed1a@condado.dev>
To: bpf@vger.kernel.org
Cc: Andrii Nakryiko <andrii@kernel.org>, 
 Eduard Zingerman <eddyz87@gmail.com>, 
 Ihor Solodrai <ihor.solodrai@linux.dev>, 
 Alexei Starovoitov <ast@kernel.org>, Daniel Borkmann <daniel@iogearbox.net>, 
 Kumar Kartikeya Dwivedi <memxor@gmail.com>, 
 Martin KaFai Lau <martin.lau@linux.dev>, Song Liu <song@kernel.org>, 
 Yonghong Song <yonghong.song@linux.dev>, Jiri Olsa <jolsa@kernel.org>, 
 Emil Tsalapatis <emil@etsalapatis.com>, Samuel Wu <wusamuel@google.com>, 
 Shuah Khan <shuah@kernel.org>, linux-kselftest@vger.kernel.org, 
 linux-kernel@vger.kernel.org, tweek@google.com, 
 =?utf-8?q?Geyslan_Greg=C3=B3rio?= <gg@condado.dev>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796644882; l=4697;
 i=gg@condado.dev; s=20261205; h=from:subject:message-id;
 bh=wKh0NEKkELCSBO5lVSBk4keIyHOVbdFw8jpvHtp+x5Q=;
 b=HgQWh13KlX/pryhnIvw8IHO9EtfELUG2jeD9s/RkiA1lUk10VIztEuKXAtt6tPaXYh9gnSJ3s
 v/jnYDcaGe+D5XngAROVUCQnzgWEvfaMlAQDTVT7oqqcUG7Ij5kioNO
X-Developer-Key: i=gg@condado.dev; a=ed25519;
 pk=iqdtnNU73f31AFToNb/1HhaWgNZlFWKaIzcm7iTVwI4=
X-Endpoint-Received: by B4 Relay for gg@condado.dev/20261205 with auth_id=1757
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a subtest that loads an object whose typed ksyms are all weak, a
variable and a kfunc pair, when libbpf finds no kernel BTF. It has to
load, and its program has to see them as absent. The object also has a
typeless ksym, so libbpf reads /proc/kallsyms, which lists the typed
variable too.

The test kernel has BTF, so the subtest runs in a child that hides
/sys/kernel/btf in a mount namespace of its own. It is skipped where
libbpf still finds kernel BTF in a vmlinux image.

Signed-off-by: Geyslan Gregório <gg@condado.dev>
---
 tools/testing/selftests/bpf/prog_tests/ksyms_btf.c | 65 ++++++++++++++++++++++
 .../selftests/bpf/progs/test_ksyms_weak_no_btf.c   | 33 +++++++++++
 2 files changed, 98 insertions(+)

diff --git a/tools/testing/selftests/bpf/prog_tests/ksyms_btf.c b/tools/testing/selftests/bpf/prog_tests/ksyms_btf.c
index 1bc3089f10fc..f96869686ea1 100644
--- a/tools/testing/selftests/bpf/prog_tests/ksyms_btf.c
+++ b/tools/testing/selftests/bpf/prog_tests/ksyms_btf.c
@@ -1,6 +1,10 @@
 // SPDX-License-Identifier: GPL-2.0
 /* Copyright (c) 2020 Google */
 
+#define _GNU_SOURCE
+#include <sched.h>
+#include <sys/mount.h>
+#include <sys/wait.h>
 #include <test_progs.h>
 #include <bpf/libbpf.h>
 #include <bpf/btf.h>
@@ -8,6 +12,7 @@
 #include "test_ksyms_btf_null_check.skel.h"
 #include "test_ksyms_weak.skel.h"
 #include "test_ksyms_weak.lskel.h"
+#include "test_ksyms_weak_no_btf.skel.h"
 #include "test_ksyms_btf_write_check.skel.h"
 #include "test_ksyms_strong_typeless.lskel.h"
 
@@ -139,6 +144,63 @@ static void test_weak_syms_lskel(void)
 	test_ksyms_weak_lskel__destroy(skel);
 }
 
+/*
+ * Runs in a child, which hides /sys/kernel/btf in a mount namespace of its
+ * own: libbpf then finds no kernel BTF, as on a kernel built without it.
+ */
+static int weak_syms_no_vmlinux_btf(void)
+{
+	LIBBPF_OPTS(bpf_test_run_opts, topts);
+	struct test_ksyms_weak_no_btf *skel;
+	struct btf *btf;
+	int prog_fd, ret = 1;
+
+	if (unshare(CLONE_NEWNS) ||
+	    mount("", "/", "", MS_REC | MS_PRIVATE, NULL))
+		return 1;
+	if (mount("none", "/sys/kernel/btf", "tmpfs", 0, NULL) &&
+	    errno != ENOENT)
+		return 1;
+
+	/* libbpf also reads kernel BTF from a vmlinux image, if it finds one */
+	btf = btf__load_vmlinux_btf();
+	if (!libbpf_get_error(btf)) {
+		btf__free(btf);
+		return 2;
+	}
+
+	skel = test_ksyms_weak_no_btf__open_and_load();
+	if (!skel)
+		return 1;
+
+	prog_fd = bpf_program__fd(skel->progs.handler);
+	if (!bpf_prog_test_run_opts(prog_fd, &topts))
+		ret = skel->data->out__typed_var || skel->data->out__kfunc;
+	test_ksyms_weak_no_btf__destroy(skel);
+	return ret;
+}
+
+static void test_weak_syms_no_vmlinux_btf(void)
+{
+	int status;
+	pid_t pid;
+
+	pid = fork();
+	if (!ASSERT_GE(pid, 0, "fork"))
+		return;
+	if (pid == 0)
+		_exit(weak_syms_no_vmlinux_btf());
+
+	if (!ASSERT_EQ(waitpid(pid, &status, 0), pid, "waitpid") ||
+	    !ASSERT_TRUE(WIFEXITED(status), "exited"))
+		return;
+	if (WEXITSTATUS(status) == 2) {
+		test__skip();
+		return;
+	}
+	ASSERT_EQ(WEXITSTATUS(status), 0, "weak ksyms without vmlinux BTF");
+}
+
 static void test_strong_typeless_lskel(void)
 {
 	struct test_ksyms_strong_typeless_lskel *skel;
@@ -199,6 +261,9 @@ void test_ksyms_btf(void)
 	if (test__start_subtest("weak_ksyms_lskel"))
 		test_weak_syms_lskel();
 
+	if (test__start_subtest("weak_ksyms_no_vmlinux_btf"))
+		test_weak_syms_no_vmlinux_btf();
+
 	if (test__start_subtest("strong_typeless_lskel"))
 		test_strong_typeless_lskel();
 
diff --git a/tools/testing/selftests/bpf/progs/test_ksyms_weak_no_btf.c b/tools/testing/selftests/bpf/progs/test_ksyms_weak_no_btf.c
new file mode 100644
index 000000000000..67c9e2ddcd27
--- /dev/null
+++ b/tools/testing/selftests/bpf/progs/test_ksyms_weak_no_btf.c
@@ -0,0 +1,33 @@
+// SPDX-License-Identifier: GPL-2.0
+
+#include "vmlinux.h"
+
+#include <bpf/bpf_helpers.h>
+
+int out__typed_var = -1;
+int out__kfunc = -1;
+__u64 out__typeless;
+
+extern const struct rq runqueues __ksym __weak;
+/* a typeless ksym makes libbpf read /proc/kallsyms, which has runqueues */
+extern const void bpf_prog_active __ksym;
+void bpf_rcu_read_lock(void) __ksym __weak;
+void bpf_rcu_read_unlock(void) __ksym __weak;
+
+SEC("raw_tp")
+int handler(const void *ctx)
+{
+	out__typed_var = bpf_ksym_exists(&runqueues);
+	out__typeless = (__u64)&bpf_prog_active;
+
+	out__kfunc = 0;
+	if (bpf_ksym_exists(bpf_rcu_read_lock)) {
+		bpf_rcu_read_lock();
+		bpf_rcu_read_unlock();
+		out__kfunc = 1;
+	}
+
+	return 0;
+}
+
+char _license[] SEC("license") = "GPL";

-- 
2.56.1

