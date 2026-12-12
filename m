From: Dickson Wu <dickson.wu@certik.com>
Date: Sat, 12 Dec 2026 02:19:47 +0000
Subject: [PATCH 6.18.y 1/2] bpf: Fix overflow of jump offset in constant
 blinding
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-bpfjit-618-v1-1-7e65b6197763@certik.com>
References: <20261212-bpfjit-618-v1-0-7e65b6197763@certik.com>
In-Reply-To: <20261212-bpfjit-618-v1-0-7e65b6197763@certik.com>
To: stable@vger.kernel.org
Cc: Alexei Starovoitov <ast@kernel.org>, 
 Kumar Kartikeya Dwivedi <memxor@gmail.com>, 
 Daniel Borkmann <daniel@iogearbox.net>, Andrii Nakryiko <andrii@kernel.org>, 
 bpf@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797041986; l=3092;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=P9/m9fCJCRuhjT7GAmDygOBQz8Rg/MYEDhdGlfAYF5I=;
 b=ugRUsALQ86gSUG9Kds9eMTglktlWbaZYScGnVsYRfpDDHFYZywY70LMoXkJcd1+4cFYrIwd8K
 RxZdGBHlgo0AqZQpzUPuqvh9D+bL0x8rxItN66ybxKPzXEqfy4nRg8X
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Alexei Starovoitov <ast@kernel.org>

commit ad139384ecddb6f3e7e3c3c12765aafae0e39670 upstream.

bpf_jit_blind_insn() rewrites 'if rX op imm goto off' into:

  AX = imm ^ rnd
  AX ^= rnd
  if rX op AX goto off

and subtracts 2 from off when the jump is backward. off is s16, so
-32767 and -32768 wrap and the jump goes 32767 insns forward, past the
end of the prog. The jump is inside the patch, hence bpf_adj_branches()
doesn't check it. The kernel crashes when such prog runs with
bpf_jit_harden=2.

Return -ERANGE in such case. bpf_jit_blind_constants() fails the same
way when blinding of other insns moves a jump out of range.

Fixes: 4f3446bb809f ("bpf: add generic constant blinding for use in jits")
Signed-off-by: Alexei Starovoitov <ast@kernel.org>
Link: https://lore.kernel.org/bpf/20260924182353.277516-1-alexei.starovoitov@gmail.com
Signed-off-by: Kumar Kartikeya Dwivedi <memxor@gmail.com>
[ adapted to 6.18.y: propagate blinding errors without verifier env ]
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
6.18.y has no verifier env argument in bpf_jit_blind_constants(), so
the error goes straight to the existing IS_ERR() path.

Tested on v6.18.67 under QEMU/KVM; see the cover letter.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.

 kernel/bpf/core.c | 11 +++++++++--
 1 file changed, 9 insertions(+), 2 deletions(-)

diff --git a/kernel/bpf/core.c b/kernel/bpf/core.c
index f6caaa1014e3e..453839c17f119 100644
--- a/kernel/bpf/core.c
+++ b/kernel/bpf/core.c
@@ -1342,7 +1342,7 @@ static int bpf_jit_blind_insn(const struct bpf_insn *from,
 {
 	struct bpf_insn *to = to_buff;
 	u32 imm_rnd = get_random_u32();
-	s16 off;
+	int off;
 
 	BUILD_BUG_ON(BPF_REG_AX  + 1 != MAX_BPF_JIT_REG);
 	BUILD_BUG_ON(MAX_BPF_REG + 1 != MAX_BPF_JIT_REG);
@@ -1418,6 +1418,8 @@ static int bpf_jit_blind_insn(const struct bpf_insn *from,
 		off = from->off;
 		if (off < 0)
 			off -= 2;
+		if (off < S16_MIN)
+			return -ERANGE;
 		*to++ = BPF_ALU64_IMM(BPF_MOV, BPF_REG_AX, imm_rnd ^ from->imm);
 		*to++ = BPF_ALU64_IMM(BPF_XOR, BPF_REG_AX, imm_rnd);
 		*to++ = BPF_JMP_REG(from->code, from->dst_reg, BPF_REG_AX, off);
@@ -1438,6 +1440,8 @@ static int bpf_jit_blind_insn(const struct bpf_insn *from,
 		off = from->off;
 		if (off < 0)
 			off -= 2;
+		if (off < S16_MIN)
+			return -ERANGE;
 		*to++ = BPF_ALU32_IMM(BPF_MOV, BPF_REG_AX, imm_rnd ^ from->imm);
 		*to++ = BPF_ALU32_IMM(BPF_XOR, BPF_REG_AX, imm_rnd);
 		*to++ = BPF_JMP32_REG(from->code, from->dst_reg, BPF_REG_AX,
@@ -1577,7 +1581,10 @@ struct bpf_prog *bpf_jit_blind_constants(struct bpf_prog *prog)
 		if (!rewritten)
 			continue;
 
-		tmp = bpf_patch_insn_single(clone, i, insn_buff, rewritten);
+		if (rewritten < 0)
+			tmp = ERR_PTR(rewritten);
+		else
+			tmp = bpf_patch_insn_single(clone, i, insn_buff, rewritten);
 		if (IS_ERR(tmp)) {
 			/* Patching may have repointed aux->prog during
 			 * realloc from the original one, so we need to

-- 
2.43.0

