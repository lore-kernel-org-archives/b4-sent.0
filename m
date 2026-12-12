From: Zhengyi Zhang <zhang.zhengyi.b1@s.mail.nagoya-u.ac.jp>
Date: Sun, 13 Dec 2026 08:02:20 +0900
Subject: [PATCH 2/2] selftests/bpf: Add uprobe trigger benchmarks on
 ENDBR64
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-uprobe-endbr-v1-2-fc7927b91c41@s.mail.nagoya-u.ac.jp>
References: <20261213-uprobe-endbr-v1-0-fc7927b91c41@s.mail.nagoya-u.ac.jp>
In-Reply-To: <20261213-uprobe-endbr-v1-0-fc7927b91c41@s.mail.nagoya-u.ac.jp>
To: Masami Hiramatsu <mhiramat@kernel.org>, Oleg Nesterov <oleg@redhat.com>, 
 Peter Zijlstra <peterz@infradead.org>, Thomas Gleixner <tglx@kernel.org>, 
 Ingo Molnar <mingo@redhat.com>, Borislav Petkov <bp@alien8.de>, 
 Dave Hansen <dave.hansen@linux.intel.com>, x86@kernel.org, 
 "H. Peter Anvin" <hpa@zytor.com>, Alexei Starovoitov <ast@kernel.org>, 
 Daniel Borkmann <daniel@iogearbox.net>, Andrii Nakryiko <andrii@kernel.org>, 
 Eduard Zingerman <eddyz87@gmail.com>, 
 Kumar Kartikeya Dwivedi <memxor@gmail.com>, 
 Martin KaFai Lau <martin.lau@linux.dev>, Song Liu <song@kernel.org>, 
 Yonghong Song <yonghong.song@linux.dev>, Jiri Olsa <jolsa@kernel.org>, 
 Emil Tsalapatis <emil@etsalapatis.com>, 
 Ihor Solodrai <ihor.solodrai@linux.dev>, Shuah Khan <shuah@kernel.org>
Cc: linux-kernel@vger.kernel.org, linux-trace-kernel@vger.kernel.org, 
 bpf@vger.kernel.org, linux-kselftest@vger.kernel.org, 
 Zhengyi Zhang <zhang.zhengyi.b1@s.mail.nagoya-u.ac.jp>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797116544; l=4421;
 i=zhang.zhengyi.b1@s.mail.nagoya-u.ac.jp; s=20261213;
 h=from:subject:message-id; bh=+2LkvNw4qj/9FAdDGBkU2g2xeZM65TQMVhd3NAIkGZU=;
 b=f2UOw2CUxbSAm+36YSw1Fozf8ockEmNN5bwCYdU4fR9y6WxtKNcRF+6VzhihxZt7foXRZxgmu
 pnWh9cFG0m8ApoxGvemnZA++66tnsHSdnnUT0juPaahXekOTjHzJaZ6
X-Developer-Key: i=zhang.zhengyi.b1@s.mail.nagoya-u.ac.jp; a=ed25519;
 pk=aKfDhjcFRLCdA0l1j8nexj59aNDwIexoZawys+SGsOM=
X-Endpoint-Received: by B4 Relay for zhang.zhengyi.b1@s.mail.nagoya-u.ac.jp/20261213 with auth_id=1858
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The uprobe trigger targets are marked __nocf_check since commit
af8d27bf15c8 ("selftests/bpf: Mark uprobe trigger functions with
nocf_check attribute"), so that a distribution's default -fcf-protection
does not put ENDBR64 in front of the instruction under test. As a result,
none of them measures a function entry as distributions build it.

Add uprobe-endbr and uretprobe-endbr, whose target starts with ENDBR64,
and run them from run_bench_uprobes.sh.

Signed-off-by: Zhengyi Zhang <zhang.zhengyi.b1@s.mail.nagoya-u.ac.jp>
---
 tools/testing/selftests/bpf/bench.c                |  4 +++
 tools/testing/selftests/bpf/benchs/bench_trigger.c | 30 ++++++++++++++++++++++
 .../selftests/bpf/benchs/run_bench_uprobes.sh      |  3 ++-
 3 files changed, 36 insertions(+), 1 deletion(-)

diff --git a/tools/testing/selftests/bpf/bench.c b/tools/testing/selftests/bpf/bench.c
index d5f494184f9d173017ba6bf1e7bc9fca64948902..8b34c8a82f541315c43013258f5cc33269381dc4 100644
--- a/tools/testing/selftests/bpf/bench.c
+++ b/tools/testing/selftests/bpf/bench.c
@@ -549,6 +549,8 @@ extern const struct bench bench_trig_uprobe_multi_nop10;
 extern const struct bench bench_trig_uretprobe_multi_nop10;
 extern const struct bench bench_trig_usdt_nop;
 extern const struct bench bench_trig_usdt_nop10;
+extern const struct bench bench_trig_uprobe_endbr;
+extern const struct bench bench_trig_uretprobe_endbr;
 #endif
 
 extern const struct bench bench_rb_libbpf;
@@ -635,6 +637,8 @@ static const struct bench *benchs[] = {
 	&bench_trig_uretprobe_multi_nop10,
 	&bench_trig_usdt_nop,
 	&bench_trig_usdt_nop10,
+	&bench_trig_uprobe_endbr,
+	&bench_trig_uretprobe_endbr,
 #endif
 	/* ringbuf/perfbuf benchmarks */
 	&bench_rb_libbpf,
diff --git a/tools/testing/selftests/bpf/benchs/bench_trigger.c b/tools/testing/selftests/bpf/benchs/bench_trigger.c
index 61513efc167a3d0700b3af3e993fc960b2d85d95..a064beeba9b2a5aaa2d6851a5eab4a363f864739 100644
--- a/tools/testing/selftests/bpf/benchs/bench_trigger.c
+++ b/tools/testing/selftests/bpf/benchs/bench_trigger.c
@@ -396,6 +396,24 @@ static void *uprobe_producer_ret(void *input)
 }
 
 #ifdef __x86_64__
+/*
+ * Function entry as emitted with -fcf-protection: it starts with ENDBR64.
+ * Naked, so that no frame setup is placed in front of it, and nocf_check,
+ * so that the compiler does not add a second ENDBR64.
+ */
+__nocf_check __weak __naked void uprobe_target_endbr(void)
+{
+	asm volatile (".byte 0xf3, 0x0f, 0x1e, 0xfa\n\t"
+		      "ret");
+}
+
+static void *uprobe_producer_endbr(void *input)
+{
+	while (true)
+		uprobe_target_endbr();
+	return NULL;
+}
+
 __nocf_check __weak void uprobe_target_nop10(void)
 {
 	asm volatile (".byte 0x66, 0x2e, 0x0f, 0x1f, 0x84, 0x00, 0x00, 0x00, 0x00, 0x00");
@@ -562,6 +580,16 @@ static void uretprobe_multi_nop10_setup(void)
 	usetup(true, true /* use_multi */, &uprobe_target_nop10);
 }
 
+static void uprobe_endbr_setup(void)
+{
+	usetup(false, false /* !use_multi */, &uprobe_target_endbr);
+}
+
+static void uretprobe_endbr_setup(void)
+{
+	usetup(true, false /* !use_multi */, &uprobe_target_endbr);
+}
+
 static void usdt_setup(const char *name)
 {
 	struct bpf_link *link;
@@ -671,4 +699,6 @@ BENCH_TRIG_USERMODE(uprobe_multi_nop10, nop10, "uprobe-multi-nop10");
 BENCH_TRIG_USERMODE(uretprobe_multi_nop10, nop10, "uretprobe-multi-nop10");
 BENCH_TRIG_USERMODE(usdt_nop, usdt_nop, "usdt-nop");
 BENCH_TRIG_USERMODE(usdt_nop10, usdt_nop10, "usdt-nop10");
+BENCH_TRIG_USERMODE(uprobe_endbr, endbr, "uprobe-endbr");
+BENCH_TRIG_USERMODE(uretprobe_endbr, endbr, "uretprobe-endbr");
 #endif
diff --git a/tools/testing/selftests/bpf/benchs/run_bench_uprobes.sh b/tools/testing/selftests/bpf/benchs/run_bench_uprobes.sh
index e490b337e9600faaa538f652d913928dc54b0931..8fca6f18020c5a176e806ef6de0830f514a56d76 100755
--- a/tools/testing/selftests/bpf/benchs/run_bench_uprobes.sh
+++ b/tools/testing/selftests/bpf/benchs/run_bench_uprobes.sh
@@ -2,7 +2,8 @@
 
 set -eufo pipefail
 
-for i in usermode-count syscall-count {uprobe,uretprobe}-{nop,push,ret,nop10} usdt-nop usdt-nop10
+for i in usermode-count syscall-count \
+	 {uprobe,uretprobe}-{nop,push,ret,nop10,endbr} usdt-nop usdt-nop10
 do
 	summary=$(sudo ./bench -w2 -d5 -a trig-$i | tail -n1 | cut -d'(' -f1 | cut -d' ' -f3-)
 	printf "%-15s: %s\n" $i "$summary"

-- 
2.47.3

