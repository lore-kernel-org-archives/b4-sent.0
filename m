From: Dickson Wu <dickson.wu@certik.com>
Date: Fri, 11 Dec 2026 04:50:32 +0000
Subject: [PATCH 6.18.y] bpf: Reject non-negative offsets in
 stack_slot_obj_get_spi()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-bpf-618-v1-1-1cbdb34e795e@certik.com>
X-B4-Tracking: v=1; b=H4sIABeBG2sC/y2Myw7CIBAAf6XZs1tdDivxV4wHHovFGGigGk3Tf
 xfU40wms0KVEqXCaVihyDPWmFMD2g3gJpOugtE3BnVQTIoI7RyQSWPw2qgjGWbN0Oq5SIiv7+k
 MPJIe33D5+fqwN3FL3/TSmipoi0lu6qpK8kvOd+x+/9/Dtn0A/S8Nz5sAAAA=
X-Change-ID: 20261211-bpf-618-fd8a271a6686
To: stable@vger.kernel.org
Cc: Xu Yunxiang <xyx2021@mail.ustc.edu.cn>, 
 Andrii Nakryiko <andrii@kernel.org>, bpf@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796964631; l=2763;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=GwR/rBR+KCpqw5Q0LkjPVUA3J/8EhYROQPVQheZhJE0=;
 b=4U8hF3yrTOu7FA4/J9+HaWPElG+W1oGCCD0GCQSuHJYykbRjmxtjfA6QMsc+8eR3b9UcN8hza
 F2/CMd4e6sZDbQ0R36w2uDrQQejmFTBDYAgvD2icv4M+WbRROhKki8Y
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Xu Yunxiang <xyx2021@mail.ustc.edu.cn>

commit 79a9172f3ab4ad8392c5e5c8944b9b7710ade620 upstream.

bpf_get_spi() computes (-off - 1) / BPF_REG_SIZE using C division,
which truncates toward zero. For off == 0, this produces spi 0, the
same index used by the valid stack slot at fp-8.

stack_slot_obj_get_spi() currently checks alignment and the resulting
spi bounds, but does not reject the non-negative offset itself. It can
therefore validate a PTR_TO_STACK register holding fp+0 against an
iterator stored at fp-8 even though the runtime receives the actual fp+0
pointer. An effectful iterator kfunc can then interpret memory outside
the BPF stack as iterator state.

Reject non-negative offsets before converting the offset to an spi. All
valid stack objects begin at a negative offset from the frame pointer.

Fixes: 06accc8779c1 ("bpf: add support for open-coded iterator loops")
Signed-off-by: Xu Yunxiang <xyx2021@mail.ustc.edu.cn>
Signed-off-by: Andrii Nakryiko <andrii@kernel.org>
Reviewed-by: Sun Jian <sun.jian.kdev@gmail.com>
Link: https://lore.kernel.org/bpf/20260920210423.345636-2-xyx2021@mail.ustc.edu.cn
[ adapted to 6.18.y: context only, off already includes reg->off here ]
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
Only the context differs: in 6.18.y off is computed as
reg->off + reg->var_off.value, so the new off >= 0 check covers the
same effective stack offset that is passed to __get_spi(). The changed
line is the upstream one.

Tested on v6.18.67:
- x86_64 W=1 build of kernel/bpf/verifier.o, base vs patched, no
  warnings; bzImage builds for both
- booted base and patched kernels under QEMU/KVM with BTF and loaded
  a program that creates a numbers iterator at fp-8 and passes fp+0
  to bpf_iter_num_next(): the base verifier accepts it, the patched
  one rejects it with "cannot pass in iter at an offset=0". The
  program was not run.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.
---
 kernel/bpf/verifier.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/kernel/bpf/verifier.c b/kernel/bpf/verifier.c
index c21799fbaf34..8a364090da9a 100644
--- a/kernel/bpf/verifier.c
+++ b/kernel/bpf/verifier.c
@@ -683,7 +683,7 @@ static int stack_slot_obj_get_spi(struct bpf_verifier_env *env, struct bpf_reg_s
 	}
 
 	off = reg->off + reg->var_off.value;
-	if (off % BPF_REG_SIZE) {
+	if (off >= 0 || off % BPF_REG_SIZE) {
 		verbose(env, "cannot pass in %s at an offset=%d\n", obj_kind, off);
 		return -EINVAL;
 	}

---
base-commit: 18432203ad73e7a43af5a25973d8c8f0746a8121
change-id: 20261211-bpf-618-fd8a271a6686

Best regards,
--  
Dickson Wu <dickson.wu@certik.com>

