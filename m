From: Enzo Venturi <rx@enzoventuri.com>
Date: Sun, 13 Dec 2026 17:59:51 -0500
Subject: [PATCH 4/4] selftests/bpf: test arenas with shared KASAN shadow
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-kasan-sparse-shadow-v1-4-9d0de5194925@enzoventuri.com>
References: <20261213-kasan-sparse-shadow-v1-0-9d0de5194925@enzoventuri.com>
In-Reply-To: <20261213-kasan-sparse-shadow-v1-0-9d0de5194925@enzoventuri.com>
To: Andrey Ryabinin <ryabinin.a.a@gmail.com>, 
 Alexander Potapenko <glider@google.com>, 
 Andrey Konovalov <andreyknvl@gmail.com>, Dmitry Vyukov <dvyukov@google.com>, 
 Vincenzo Frascino <vincenzo.frascino@arm.com>, 
 Andrew Morton <akpm@linux-foundation.org>, Jonathan Corbet <corbet@lwn.net>, 
 Randy Dunlap <rdunlap@infradead.org>, Uladzislau Rezki <urezki@gmail.com>, 
 Alexei Starovoitov <ast@kernel.org>, Daniel Borkmann <daniel@iogearbox.net>, 
 Andrii Nakryiko <andrii@kernel.org>, Eduard Zingerman <eddyz87@gmail.com>, 
 Kumar Kartikeya Dwivedi <memxor@gmail.com>, 
 Martin KaFai Lau <martin.lau@linux.dev>, Song Liu <song@kernel.org>, 
 Yonghong Song <yonghong.song@linux.dev>, Jiri Olsa <jolsa@kernel.org>, 
 Emil Tsalapatis <emil@etsalapatis.com>, 
 Ihor Solodrai <ihor.solodrai@linux.dev>, Shuah Khan <shuah@kernel.org>
Cc: kasan-dev@googlegroups.com, linux-mm@kvack.org, 
 linux-doc@vger.kernel.org, linux-kernel@vger.kernel.org, 
 bpf@vger.kernel.org, linux-kselftest@vger.kernel.org, 
 Enzo Venturi <rx@enzoventuri.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=5879; i=rx@enzoventuri.com;
 h=from:subject:message-id; bh=XDYnk3ToQVdXNMs7xPXv0ulvf3gWthJODB+fiIDEeTU=;
 b=owGbwMvMwCUWa2A3rdeuehnjabUkhmx55Sme2qFGu+4FalolT7VnW2oe7jzvPB/vqw1VN7+xS
 hbsM6zqmMjCIMbFYCmmyPL5+yK32X/yJ/W2PFKCmcPKBDJEWqSBAQhYGPhyE/NKjXSM9Ey1DfUM
 gQwdIwYuTgGYapXdjAwfZzfe28udKfpLLtyYZ+3nLYG8XztyV8+Z77LHyFozYmoKwz/FohWn+04
 sP5DKKNSnWs6sPPObfbDTNl6GG0fXXUlYwMcAAA==
X-Developer-Key: i=rx@enzoventuri.com; a=openpgp;
 fpr=6610CDB0C745DECA18C5BECAD65DC95183336518
X-Endpoint-Received: by B4 Relay for rx@enzoventuri.com/default with auth_id=1866
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a serial BPF selftest covering two concurrent arenas with user mmap
accesses across boundary and interior shadow buckets, kfunc reads and
writes on allocated pages, scratch-page recovery on an unpopulated
interior offset (64 pages past allocation), and page free/reallocation
reuse under shared KASAN shadow backing.

Keep the test serial and limited to two concurrent arenas so it stays
within memory limits when shared shadow is unavailable, and skip when
BPF arenas are unsupported.

Signed-off-by: Enzo Venturi <rx@enzoventuri.com>
---
 .../selftests/bpf/prog_tests/arena_shadow.c        | 118 +++++++++++++++++++++
 tools/testing/selftests/bpf/progs/arena_shadow.c   |  66 ++++++++++++
 2 files changed, 184 insertions(+)

diff --git a/tools/testing/selftests/bpf/prog_tests/arena_shadow.c b/tools/testing/selftests/bpf/prog_tests/arena_shadow.c
new file mode 100644
index 000000000..0f526ebf4
--- /dev/null
+++ b/tools/testing/selftests/bpf/prog_tests/arena_shadow.c
@@ -0,0 +1,118 @@
+// SPDX-License-Identifier: GPL-2.0
+
+#include <sys/mman.h>
+#include <test_progs.h>
+#ifndef PAGE_SIZE /* on some archs it comes in sys/user.h */
+#include <unistd.h>
+#define PAGE_SIZE getpagesize()
+#endif
+
+#include "arena_shadow.skel.h"
+
+/*
+ * Verify two concurrent BPF arenas with user mmap and page accesses spanning
+ * both boundary pages and multiple shared-shadow interior buckets.
+ */
+static void test_basic_lifecycle(void)
+{
+	const int nr_arenas = 2;
+	const size_t nr_pages = 128;
+	const size_t offsets[] = { 0, 1, 16, 64, 127 };
+	int fds[2] = { -1, -1 };
+	void *maps[2] = { MAP_FAILED, MAP_FAILED };
+	size_t map_sz = nr_pages * PAGE_SIZE;
+	int i, j;
+
+	for (i = 0; i < nr_arenas; i++) {
+		LIBBPF_OPTS(bpf_map_create_opts, opts,
+			    .map_flags = BPF_F_MMAPABLE,
+		);
+
+		fds[i] = bpf_map_create(BPF_MAP_TYPE_ARENA, NULL, 0, 0,
+					nr_pages, &opts);
+		if (fds[i] == -EOPNOTSUPP) {
+			test__skip();
+			goto cleanup;
+		}
+		if (!ASSERT_GE(fds[i], 0, "arena_create"))
+			goto cleanup;
+
+		maps[i] = mmap(NULL, map_sz, PROT_READ | PROT_WRITE,
+			       MAP_SHARED, fds[i], 0);
+		if (!ASSERT_NEQ(maps[i], MAP_FAILED, "arena_mmap"))
+			goto cleanup;
+
+		for (j = 0; j < ARRAY_SIZE(offsets); j++) {
+			__u64 *p = (__u64 *)((char *)maps[i] +
+					     offsets[j] * PAGE_SIZE);
+			__u64 val = 0x1000ULL + ((__u64)i << 16) + offsets[j];
+
+			WRITE_ONCE(*p, val);
+			ASSERT_EQ(READ_ONCE(*p), val, "arena_rw");
+		}
+	}
+
+cleanup:
+	for (i = 0; i < nr_arenas; i++) {
+		if (maps[i] != MAP_FAILED)
+			munmap(maps[i], map_sz);
+		if (fds[i] >= 0)
+			close(fds[i]);
+	}
+}
+
+/*
+ * Verify kfunc reads/writes on allocated arena pages, scratch-page recovery on
+ * an unpopulated interior offset, and page allocation/free reuse.
+ */
+static void test_kfunc_shared_shadow(void)
+{
+	struct bpf_test_run_opts opts = { .sz = sizeof(opts) };
+	struct arena_shadow *skel;
+	int err;
+
+#if !defined(__x86_64__) && !defined(__aarch64__)
+	test__skip();
+	return;
+#endif
+	if (!env.has_testmod) {
+		test__skip();
+		return;
+	}
+
+	skel = arena_shadow__open();
+	if (!ASSERT_OK_PTR(skel, "open"))
+		return;
+
+	err = bpf_program__set_autoload(skel->progs.kfunc_shared_shadow, true);
+	if (!ASSERT_OK(err, "autoload"))
+		goto out;
+
+	err = arena_shadow__load(skel);
+	if (err == -EOPNOTSUPP) {
+		test__skip();
+		goto out;
+	}
+	if (!ASSERT_OK(err, "load"))
+		goto out;
+
+	err = bpf_prog_test_run_opts(bpf_program__fd(skel->progs.kfunc_shared_shadow),
+				     &opts);
+	if (!ASSERT_OK(err, "kfunc_run"))
+		goto out;
+	if (skel->bss->skip)
+		test__skip();
+	else
+		ASSERT_OK(opts.retval, "kfunc_ret");
+
+out:
+	arena_shadow__destroy(skel);
+}
+
+void serial_test_arena_shadow(void)
+{
+	if (test__start_subtest("basic_lifecycle"))
+		test_basic_lifecycle();
+	if (test__start_subtest("kfunc_shared_shadow"))
+		test_kfunc_shared_shadow();
+}
diff --git a/tools/testing/selftests/bpf/progs/arena_shadow.c b/tools/testing/selftests/bpf/progs/arena_shadow.c
new file mode 100644
index 000000000..bb0da7f3f
--- /dev/null
+++ b/tools/testing/selftests/bpf/progs/arena_shadow.c
@@ -0,0 +1,66 @@
+// SPDX-License-Identifier: GPL-2.0
+
+#define BPF_NO_KFUNC_PROTOTYPES
+#include <vmlinux.h>
+#include <bpf/bpf_helpers.h>
+#include "bpf_experimental.h"
+#include <bpf_arena_common.h>
+
+extern __u64 bpf_kfunc_arena_arg_test(__u64 *val__arena) __weak __ksym;
+
+struct {
+	__uint(type, BPF_MAP_TYPE_ARENA);
+	__uint(map_flags, BPF_F_MMAPABLE);
+	__uint(max_entries, 128);
+#ifdef __TARGET_ARCH_arm64
+	__ulong(map_extra, 0x1ull << 32);
+#else
+	__ulong(map_extra, 0x1ull << 44);
+#endif
+} arena SEC(".maps");
+
+bool skip;
+volatile u64 stash;
+
+SEC("?syscall")
+int kfunc_shared_shadow(void *ctx)
+{
+#ifdef __BPF_FEATURE_ADDR_SPACE_CAST
+	u64 __arena *val;
+	u64 old;
+
+	val = bpf_arena_alloc_pages(&arena, NULL, 1, NUMA_NO_NODE, 0);
+	if (!val)
+		return 1;
+
+	*val = 0x55;
+	old = bpf_kfunc_arena_arg_test((u64 *)val);
+	if (old != 0x55 || *val != 0x56) {
+		bpf_arena_free_pages(&arena, val, 1);
+		return 2;
+	}
+
+	/* Unpopulated interior offset must pass KASAN and recover via scratch. */
+	stash = (u64)val + 64ULL * PAGE_SIZE;
+	bpf_kfunc_arena_arg_test((u64 *)stash);
+
+	/* Release and reallocate to verify allocation/free lifecycle. */
+	bpf_arena_free_pages(&arena, val, 1);
+
+	val = bpf_arena_alloc_pages(&arena, NULL, 1, NUMA_NO_NODE, 0);
+	if (!val)
+		return 3;
+	*val = 0xaa;
+	old = bpf_kfunc_arena_arg_test((u64 *)val);
+	bpf_arena_free_pages(&arena, val, 1);
+	if (old != 0xaa)
+		return 4;
+
+	return 0;
+#else
+	skip = true;
+	return 0;
+#endif
+}
+
+char _license[] SEC("license") = "GPL";

-- 
2.56.1

