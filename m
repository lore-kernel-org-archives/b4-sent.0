From: John Earle <John.Earle@Blackchamber.io>
Date: Tue, 15 Dec 2026 19:34:20 -0500
Subject: [PATCH bpf 3/3] selftests/bpf: Test btf__relocate() with non-split
 BTF and split base
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-btf-relocate-split-base-v1-3-5d742a416c02@Blackchamber.io>
References: <20261215-btf-relocate-split-base-v1-0-5d742a416c02@Blackchamber.io>
In-Reply-To: <20261215-btf-relocate-split-base-v1-0-5d742a416c02@Blackchamber.io>
To: Andrii Nakryiko <andrii@kernel.org>, 
 Eduard Zingerman <eddyz87@gmail.com>, 
 Ihor Solodrai <ihor.solodrai@linux.dev>, 
 Alexei Starovoitov <ast@kernel.org>, Daniel Borkmann <daniel@iogearbox.net>, 
 Kumar Kartikeya Dwivedi <memxor@gmail.com>, 
 Martin KaFai Lau <martin.lau@linux.dev>, Song Liu <song@kernel.org>, 
 Yonghong Song <yonghong.song@linux.dev>, Jiri Olsa <jolsa@kernel.org>, 
 Emil Tsalapatis <emil@etsalapatis.com>, Shuah Khan <shuah@kernel.org>
Cc: Alan Maguire <alan.maguire@oracle.com>, bpf@vger.kernel.org, 
 linux-kselftest@vger.kernel.org, John Earle <John.Earle@Blackchamber.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797381266; l=4013;
 i=John.Earle@Blackchamber.io; s=20261216; h=from:subject:message-id;
 bh=Pf3WR2g2sj3sG63ZcdCaa0OMMxOX1apYfyLUgc4QvXY=;
 b=2gLYaNq6BGjZjcPNwcFcxJhB8aT0yHAN09JalGZ2YcR2PYc+1g776hHwvPX2rrdodMkqH8doH
 7TT2S2IvzRpDIRCvMXxfOn+idBbYWJayWj718uzxjGV+HUrJGy8S+e2
X-Developer-Key: i=John.Earle@Blackchamber.io; a=ed25519;
 pk=8/3O4pRk65ivk41y2BSa1u9/x8MvMcsIZaktS2alN9c=
X-Endpoint-Received: by B4 Relay for John.Earle@Blackchamber.io/20261216 with auth_id=1894
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add two btf_distill subtests:

- relocate_non_split_err: btf__relocate() on non-split BTF returns
  -EINVAL instead of dereferencing a NULL distilled base.
- distilled_base_split_base_err: relocating distilled split BTF against
  base BTF that is itself split returns -EINVAL. The split base's own
  base carries a long name, so before the fix its name offsets index
  past the end of base_name_cnt[].

Signed-off-by: John Earle <John.Earle@Blackchamber.io>
---
 .../testing/selftests/bpf/prog_tests/btf_distill.c | 74 ++++++++++++++++++++++
 1 file changed, 74 insertions(+)

diff --git a/tools/testing/selftests/bpf/prog_tests/btf_distill.c b/tools/testing/selftests/bpf/prog_tests/btf_distill.c
index f0900b47f..b0e66d6bd 100644
--- a/tools/testing/selftests/bpf/prog_tests/btf_distill.c
+++ b/tools/testing/selftests/bpf/prog_tests/btf_distill.c
@@ -775,6 +775,76 @@ static void test_distilled_loc(void)
 	btf__free(btf1);
 }
 
+/* btf__relocate() takes split BTF; non-split BTF has no distilled base and
+ * must be rejected.
+ */
+static void test_relocate_non_split_err(void)
+{
+	struct btf *btf1 = NULL, *btf2 = NULL;
+
+	btf1 = btf__new_empty();
+	if (!ASSERT_OK_PTR(btf1, "empty_main_btf"))
+		return;
+	btf__add_int(btf1, "int", 4, BTF_INT_SIGNED);   /* [1] int */
+	btf2 = btf__new_empty();
+	if (!ASSERT_OK_PTR(btf2, "empty_reloc_btf"))
+		goto cleanup;
+	btf__add_int(btf2, "int", 4, BTF_INT_SIGNED);   /* [1] int */
+	ASSERT_EQ(btf__relocate(btf1, btf2), -EINVAL, "relocate_non_split");
+cleanup:
+	btf__free(btf2);
+	btf__free(btf1);
+}
+
+/* Relocation against base BTF that is itself split must be rejected. The
+ * long name in the split base's own base puts the split base's name offsets
+ * beyond its own string section.
+ */
+static void test_distilled_base_split_base_err(void)
+{
+	struct btf *btf1 = NULL, *btf2 = NULL, *btf3 = NULL, *btf4 = NULL;
+	struct btf *btf5 = NULL, *btf6 = NULL;
+
+	btf1 = btf__new_empty();
+	if (!ASSERT_OK_PTR(btf1, "empty_main_btf"))
+		return;
+	btf__add_int(btf1, "int", 4, BTF_INT_SIGNED);   /* [1] int */
+	btf__add_struct(btf1, "s1", 4);                 /* [2] struct s1 { */
+	btf__add_field(btf1, "f1", 1, 0, 0);            /*      int f1; } */
+	btf2 = btf__new_empty_split(btf1);
+	if (!ASSERT_OK_PTR(btf2, "empty_split_btf"))
+		goto cleanup;
+	btf__add_ptr(btf2, 2);                          /* [3] ptr to struct s1 */
+	if (!ASSERT_EQ(0, btf__distill_base(btf2, &btf3, &btf4),
+		       "distilled_base") ||
+	    !ASSERT_OK_PTR(btf3, "distilled_base") ||
+	    !ASSERT_OK_PTR(btf4, "distilled_split"))
+		goto cleanup;
+
+	btf5 = btf__new_empty();
+	if (!ASSERT_OK_PTR(btf5, "empty_reloc_btf"))
+		goto cleanup;
+	btf__add_int(btf5, "int", 4, BTF_INT_SIGNED);   /* [1] int */
+	btf__add_struct(btf5, "s1", 4);                 /* [2] struct s1 { */
+	btf__add_field(btf5, "f1", 1, 0, 0);            /*      int f1; } */
+	btf__add_struct(btf5, "a_long_struct_name_in_the_base_of_the_base", 4);
+	btf__add_field(btf5, "f1", 1, 0, 0);            /* [3] */
+	btf6 = btf__new_empty_split(btf5);
+	if (!ASSERT_OK_PTR(btf6, "empty_reloc_split_btf"))
+		goto cleanup;
+	btf__add_struct(btf6, "m", 4);                  /* [4] struct m { */
+	btf__add_field(btf6, "f1", 1, 0, 0);            /*      int f1; } */
+	ASSERT_EQ(btf__relocate(btf4, btf6), -EINVAL, "relocate_split_base");
+
+cleanup:
+	btf__free(btf6);
+	btf__free(btf5);
+	btf__free(btf4);
+	btf__free(btf3);
+	btf__free(btf2);
+	btf__free(btf1);
+}
+
 void test_btf_distill(void)
 {
 	if (test__start_subtest("distilled_base"))
@@ -795,4 +865,8 @@ void test_btf_distill(void)
 		test_distilled_endianness();
 	if (test__start_subtest("distilled_loc"))
 		test_distilled_loc();
+	if (test__start_subtest("relocate_non_split_err"))
+		test_relocate_non_split_err();
+	if (test__start_subtest("distilled_base_split_base_err"))
+		test_distilled_base_split_base_err();
 }

-- 
Git-157)

