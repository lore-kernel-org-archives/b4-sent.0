From: Zhengyi Zhang <zhang.zhengyi.b1@s.mail.nagoya-u.ac.jp>
Date: Sun, 13 Dec 2026 08:02:19 +0900
Subject: [PATCH 1/2] uprobes/x86: Emulate ENDBR as NOP
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-uprobe-endbr-v1-1-fc7927b91c41@s.mail.nagoya-u.ac.jp>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797116544; l=3353;
 i=zhang.zhengyi.b1@s.mail.nagoya-u.ac.jp; s=20261213;
 h=from:subject:message-id; bh=WEIoX6Nz6TanKT0Uqyo61HUawhQQyNMNKbrHeF/TQg8=;
 b=43WsqO6TROGQluRZHKy5x9ntgP8+Rnc6cUp3xtaeawPBUgK31OMfKK5oEdiBK6WhRsZfOTCSe
 Aon5Qjd3vYdBhsVo33gaBy8qrXsONM8sK4jA3cEu4gPNr5sBu25vS+8
X-Developer-Key: i=zhang.zhengyi.b1@s.mail.nagoya-u.ac.jp; a=ed25519;
 pk=aKfDhjcFRLCdA0l1j8nexj59aNDwIexoZawys+SGsOM=
X-Endpoint-Received: by B4 Relay for zhang.zhengyi.b1@s.mail.nagoya-u.ac.jp/20261213 with auth_id=1858
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

With -fcf-protection, which Fedora and Ubuntu build their packages with,
most functions start with ENDBR64, so a uprobe on a function entry lands
on it. branch_setup_xol_ops() does not handle ENDBR, so every hit
single-steps it out of line and takes a second trap.

User space IBT is not supported, so ENDBR executes as a NOP there.
Emulate it as one, like the NOPs handled since commit 610f6e14c29d
("uprobes/x86: Add support to emulate NOP instructions"). Commit
e7ed9d9bd037 ("uprobes/x86: Emulate push insns for uprobe on x86") made
entry probes cheap for functions starting with "push %rbp"; with ENDBR64
in front of the push, that no longer applies.

Check for ENDBR here rather than in insn_is_nop(), which is also used
for kernel text, where ENDBR matters. If user space IBT is ever
supported, uprobes must not put INT3 on ENDBR in IBT-enabled tasks; the
comment notes this.

trig-uprobe-endbr and trig-uretprobe-endbr (next patch), M/s, KVM guest
on an i5-1240P host:

                    before   after
  uprobe-endbr        0.38    3.15
  uprobe-nop          3.12    3.15
  uretprobe-endbr     0.34    2.03
  uretprobe-nop       2.02    2.03

On the bare-metal host (Linux 6.12, unpatched), uprobe-endbr runs at
0.90 M/s against 2.79 M/s for uprobe-nop.

Signed-off-by: Zhengyi Zhang <zhang.zhengyi.b1@s.mail.nagoya-u.ac.jp>
---
 arch/x86/kernel/uprobes.c | 30 +++++++++++++++++++++++++++++-
 1 file changed, 29 insertions(+), 1 deletion(-)

diff --git a/arch/x86/kernel/uprobes.c b/arch/x86/kernel/uprobes.c
index fc07bcd0f4627c7bd32bf32155dedeb9617e5114..7c2d8bb81573f389d83e3ad6a2ff2dc48ae6a1e3 100644
--- a/arch/x86/kernel/uprobes.c
+++ b/arch/x86/kernel/uprobes.c
@@ -1484,13 +1484,41 @@ static const struct uprobe_xol_ops push_xol_ops = {
 	.emulate  = push_emulate_op,
 };
 
+/*
+ * ENDBR64 (f3 0f 1e fa) and ENDBR32 (f3 0f 1e fb) have an effect only when
+ * indirect branch tracking is enabled for the task, which the kernel does not
+ * support for user space; until then they execute as NOPs. Code built with
+ * -fcf-protection starts most functions with ENDBR, so this is where function
+ * entry uprobes land. Emulate it like a NOP rather than single-stepping it out
+ * of line.
+ *
+ * If user space IBT is ever supported, a uprobe must not replace ENDBR with
+ * INT3 in an IBT-enabled task (an indirect branch would raise #CP before the
+ * uprobe runs), so this needs to be revisited then.
+ */
+static bool insn_is_endbr(struct insn *insn)
+{
+	/*
+	 * Match the decoded fields, not the four raw bytes: a compare against
+	 * the 0xfa1e0ff3 immediate would put an ENDBR64 into kernel text.
+	 */
+	return insn->length == 4 &&
+	       insn->prefixes.nbytes == 1 &&
+	       insn->prefixes.bytes[0] == 0xf3 &&
+	       insn->opcode.nbytes == 2 &&
+	       OPCODE1(insn) == 0x0f &&
+	       OPCODE2(insn) == 0x1e &&
+	       insn->modrm.nbytes == 1 &&
+	       (insn->modrm.value == 0xfa || insn->modrm.value == 0xfb);
+}
+
 /* Returns -ENOSYS if branch_xol_ops doesn't handle this insn */
 static int branch_setup_xol_ops(struct arch_uprobe *auprobe, struct insn *insn)
 {
 	u8 opc1 = OPCODE1(insn);
 	insn_byte_t p;
 
-	if (insn_is_nop(insn))
+	if (insn_is_nop(insn) || insn_is_endbr(insn))
 		goto setup;
 
 	switch (opc1) {

-- 
2.47.3

