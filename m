From: Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
Date: Sun, 20 Dec 2026 13:04:07 +0200
Subject: [PATCH 1/3] KVM: x86: Store 16 bits for MOV/SLDT/STR to memory,
 even with REX.W
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-kvm-emulate-store-sreg-v1-1-60d4c67cf162@ahmedabdelfattah.dev>
References: <20261220-kvm-emulate-store-sreg-v1-0-60d4c67cf162@ahmedabdelfattah.dev>
In-Reply-To: <20261220-kvm-emulate-store-sreg-v1-0-60d4c67cf162@ahmedabdelfattah.dev>
To: Sean Christopherson <seanjc@google.com>, 
 Paolo Bonzini <pbonzini@redhat.com>
Cc: Nadav Amit <nadav.amit@gmail.com>, kvm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797764648; l=1869;
 i=me@ahmedabdelfattah.dev; s=20261106; h=from:subject:message-id;
 bh=amLY4HtfWSGmry4Kz3uG1qhnt28nguew6OcfJfzLv3E=;
 b=sjFfNuErCXdFLKXWeJ6S/y6ABzCfrbvDetTB7NX4Kctua7li9CdA8J/i4F4GFuzrc1F1nqUvZ
 EhcSxb+Kle+BOjuceFaySUQ5SuUNE01epyjSazzPoZFGsepyDJq8TEP
X-Developer-Key: i=me@ahmedabdelfattah.dev; a=ed25519;
 pk=DHEHKU4PddrkJ/iYMZpwyyXsFyIQ6ySjTttKLrt9YqI=
X-Endpoint-Received: by B4 Relay for me@ahmedabdelfattah.dev/20261106 with auth_id=1438
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Make em_store_sreg() store two bytes whenever the destination is memory,
not only when the operand size is 32 bits.

The memory forms of MOV from a segment register, SLDT and STR always store
a 16-bit selector.  With REX.W, the operand size is 64 bits, and KVM writes
the zero-extended selector as a quadword, overwriting the six bytes that
follow the operand.  The SDM gives a 16-bit memory operand for all three:
"REX.W + 8C /r  MOV r64/m16, Sreg", "If the destination is memory and
operand size is 64, SLDT will write the 16-bit selector to memory as a
16-bit quantity, regardless of the operand size", and for STR in 64-bit
mode, "The size of the memory operand is fixed at 16 bits."  A Kaby Lake
CPU stores two bytes for all three.  em_smsw() already handles SMSW this
way.

KVM emulates SLDT and STR when it emulates UMIP, i.e. when the guest sets
CR4.UMIP on an Intel CPU without UMIP, and emulates MOV from a segment
register when the destination is MMIO or a write-protected page.  Found by
inspection; Linux's store_ldt() doesn't use REX.W.

Fixes: b5bbf10ee6b6 ("KVM: x86: Emulation of MOV-sreg to memory uses incorrect size")
Fixes: dd307d017b44 ("KVM: x86: emulate sldt and str")
Signed-off-by: Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
---
 arch/x86/kvm/emulate.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/arch/x86/kvm/emulate.c b/arch/x86/kvm/emulate.c
index e071b1de1dac..a31b2ab4c557 100644
--- a/arch/x86/kvm/emulate.c
+++ b/arch/x86/kvm/emulate.c
@@ -3353,7 +3353,7 @@ static int em_store_sreg(struct x86_emulate_ctxt *ctxt, int segment)
 		return emulate_gp(ctxt, 0);
 
 	ctxt->dst.val = get_segment_selector(ctxt, segment);
-	if (ctxt->dst.bytes == 4 && ctxt->dst.type == OP_MEM)
+	if (ctxt->dst.type == OP_MEM)
 		ctxt->dst.bytes = 2;
 	return X86EMUL_CONTINUE;
 }

-- 
2.55.0

