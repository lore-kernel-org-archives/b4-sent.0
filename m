From: =?utf-8?q?Geyslan_Greg=C3=B3rio?= <gg@condado.dev>
Date: Mon, 21 Dec 2026 10:29:02 -0300
Subject: [PATCH bpf-next 2/2] selftests/bpf: Test a weak typed ksym that
 only kallsyms has
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261221-libbpf-typed-ksyms-kallsyms-v1-2-4bbeb7f63aa4@condado.dev>
References: <20261221-libbpf-typed-ksyms-kallsyms-v1-0-4bbeb7f63aa4@condado.dev>
In-Reply-To: <20261221-libbpf-typed-ksyms-kallsyms-v1-0-4bbeb7f63aa4@condado.dev>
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
 linux-kernel@vger.kernel.org, tweek@google.com, Hao Luo <haoluo@google.com>, 
 =?utf-8?q?Geyslan_Greg=C3=B3rio?= <gg@condado.dev>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797859740; l=3035;
 i=gg@condado.dev; s=20261205; h=from:subject:message-id;
 bh=MM6JnOG3bu234tEmMHA+AXgr/hVwZfeVdnXoVGMQjO4=;
 b=w5xfJNHRYQWEojv4d+DB21AH/v7RAEcbAqsXCact1oh27MTgka9VOY5+Yc7L5fnEvRJy0R/39
 curm5c5QWvnCjWTKdDhLIREBM1sBwPWT+fGQ3v+Zlqg86Fy+L4YgQ8t
X-Developer-Key: i=gg@condado.dev; a=ed25519;
 pk=iqdtnNU73f31AFToNb/1HhaWgNZlFWKaIzcm7iTVwI4=
X-Endpoint-Received: by B4 Relay for gg@condado.dev/20261205 with auth_id=1757
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

test_ksyms_weak has a typeless ksym, so libbpf reads /proc/kallsyms
for it. Add a weak typed ksym of init_task, which kallsyms lists but
kernel BTF does not: BTF describes only per-CPU variables. It must
read as absent in both the skeleton and the light skeleton.

Without the previous patch the skeleton fails to load:

  pseudo btf_id 0 in ldimm64 isn't KIND_VAR or KIND_FUNC

Signed-off-by: Geyslan Gregório <gg@condado.dev>
---
 tools/testing/selftests/bpf/prog_tests/ksyms_btf.c  |  2 ++
 tools/testing/selftests/bpf/progs/test_ksyms_weak.c | 10 ++++++++++
 2 files changed, 12 insertions(+)

diff --git a/tools/testing/selftests/bpf/prog_tests/ksyms_btf.c b/tools/testing/selftests/bpf/prog_tests/ksyms_btf.c
index 1bc3089f10fc..66680e751f62 100644
--- a/tools/testing/selftests/bpf/prog_tests/ksyms_btf.c
+++ b/tools/testing/selftests/bpf/prog_tests/ksyms_btf.c
@@ -107,6 +107,7 @@ static void test_weak_syms(void)
 	ASSERT_NEQ(data->out__existing_typeless, -1, "existing typeless ksym");
 	ASSERT_EQ(data->out__non_existent_typeless, 0, "nonexistent typeless ksym");
 	ASSERT_EQ(data->out__non_existent_typed, 0, "nonexistent typed ksym");
+	ASSERT_EQ(data->out__kallsyms_typed, 0, "kallsyms-only typed ksym");
 
 cleanup:
 	test_ksyms_weak__destroy(skel);
@@ -134,6 +135,7 @@ static void test_weak_syms_lskel(void)
 	ASSERT_NEQ(data->out__existing_typeless, -1, "existing typeless ksym");
 	ASSERT_EQ(data->out__non_existent_typeless, 0, "nonexistent typeless ksym");
 	ASSERT_EQ(data->out__non_existent_typed, 0, "nonexistent typed ksym");
+	ASSERT_EQ(data->out__kallsyms_typed, 0, "kallsyms-only typed ksym");
 
 cleanup:
 	test_ksyms_weak_lskel__destroy(skel);
diff --git a/tools/testing/selftests/bpf/progs/test_ksyms_weak.c b/tools/testing/selftests/bpf/progs/test_ksyms_weak.c
index d00268c91e19..026d7964d230 100644
--- a/tools/testing/selftests/bpf/progs/test_ksyms_weak.c
+++ b/tools/testing/selftests/bpf/progs/test_ksyms_weak.c
@@ -14,6 +14,7 @@ __u64 out__existing_typeless = -1;
 
 __u64 out__non_existent_typeless = -1;
 __u64 out__non_existent_typed = -1;
+int out__kallsyms_typed = -1;
 
 /* existing weak symbols */
 
@@ -33,6 +34,12 @@ extern const void bpf_link_fops1 __ksym __weak;
 extern const int bpf_link_fops2 __ksym __weak;
 void invalid_kfunc(void) __ksym __weak;
 
+/*
+ * typed symbol that kallsyms has but kernel BTF does not, as BTF describes
+ * only per-CPU variables: defaults to zero.
+ */
+extern const struct task_struct init_task __ksym __weak;
+
 SEC("raw_tp/sys_enter")
 int pass_handler(const void *ctx)
 {
@@ -53,6 +60,9 @@ int pass_handler(const void *ctx)
 	if (&bpf_link_fops2) /* can't happen */
 		out__non_existent_typed = (__u64)bpf_per_cpu_ptr(&bpf_link_fops2, 0);
 
+	/* tests a typed symbol that only kallsyms has. */
+	out__kallsyms_typed = bpf_ksym_exists(&init_task);
+
 	if (!bpf_ksym_exists(bpf_task_acquire))
 		/* dead code won't be seen by the verifier */
 		bpf_task_acquire(0);

-- 
2.56.1

